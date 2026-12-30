"""Short-lived system bus clients. Subscriptions exist only for the open page."""

import json
import os
from pathlib import Path
import signal
import sys

import gi
from gi.repository import Gio, GLib

try:
    gi.require_version("GLibUnix", "2.0")
    from gi.repository import GLibUnix
    watch_signal = GLibUnix.signal_add
except (ImportError, ValueError):
    watch_signal = GLib.unix_signal_add

sys.path.insert(0, str(Path(__file__).resolve().parent))
from network import Network

V = GLib.Variant
FLAGS = Gio.DBusCallFlags.NO_AUTO_START
PROPS = "org.freedesktop.DBus.Properties"
BLUEZ = "org.bluez"
ADAPTER = BLUEZ + ".Adapter1"
DEVICE = BLUEZ + ".Device1"
DBUS = "org.freedesktop.DBus"


class Bluetooth:
    service = BLUEZ

    def __init__(self, bus):
        self.bus = bus
        self.owned = ""
        self.timeout = 0
        self.devices = {}
        self.adapter = ""

    def snapshot(self):
        objects, = self.bus.call("/", "org.freedesktop.DBus.ObjectManager", "GetManagedObjects")
        adapters = {p: obj[ADAPTER] for p, obj in objects.items() if ADAPTER in obj}
        if self.adapter not in adapters:
            self.adapter = next(iter(adapters), "")
        active = adapters.get(self.adapter, {})
        if self.owned and not active.get("Discovering"):
            self.release()
        self.devices = {p: obj[DEVICE] for p, obj in objects.items()
                        if obj.get(DEVICE, {}).get("Adapter") == self.adapter}
        rows = [dict(path=p, name=d.get("Alias") or d.get("Name") or d.get("Address"),
                     paired=d.get("Paired", False), connected=d.get("Connected", False),
                     blocked=d.get("Blocked", False)) for p, d in self.devices.items()]
        return dict(adapter=self.adapter, name=active.get("Alias") or active.get("Address"),
                    enabled=active.get("Powered", False), scanning=active.get("Discovering", False),
                    owned=bool(self.owned), devices=sorted(rows, key=lambda d: not d["connected"]))

    def changed(self, path, interface, signal, args):
        if signal == "PropertiesChanged":
            return bool(set(args[1]) & {"Powered", "Discovering", "Alias", "Connected", "Paired", "Blocked"})
        return signal in ("InterfacesAdded", "InterfacesRemoved")

    def release(self):
        if self.timeout:
            GLib.source_remove(self.timeout)
            self.timeout = 0
        if self.owned:
            path, self.owned = self.owned, ""
            try:
                self.bus.call(path, ADAPTER, "StopDiscovery")
            except GLib.Error:
                self.bus.problem = "failed"

    def expire(self):
        self.timeout = 0
        self.release()
        self.bus.refresh()
        return False

    def action(self, request):
        name = request["action"]
        if not self.adapter:
            raise ValueError("Missing adapter")
        if name == "power":
            return self.bus.set(self.adapter, ADAPTER, "Powered", V("b", request["value"]))
        if name == "discover":
            if self.owned:
                self.release()
            else:
                self.bus.call(self.adapter, ADAPTER, "StartDiscovery")
                self.owned = self.adapter
                self.timeout = GLib.timeout_add_seconds(25, self.expire)
            return
        path = request["device"]
        if path not in self.devices:
            raise ValueError("Device removed")
        # Pair uses the desktop's existing default BlueZ agent. Do not trust devices automatically.
        method = {"pair": "Pair", "connect": "Connect", "disconnect": "Disconnect"}[name]
        self.bus.send(path, DEVICE, method)


class Power:
    services = ("org.freedesktop.UPower.PowerProfiles", "net.hadess.PowerProfiles")

    def __init__(self, bus):
        self.bus = bus
        self.service = next((s for s in self.services if bus.owner(s)), self.services[0])
        self.path = "/" + self.service.replace(".", "/")
        self.profiles = []

    def snapshot(self):
        props = self.bus.properties(self.path, self.service)
        self.profiles = [row["Profile"] for row in props["Profiles"]
                         if row.get("Profile") in ("power-saver", "balanced", "performance")]
        return dict(current=props["ActiveProfile"], profiles=self.profiles,
                    degraded=props.get("PerformanceDegraded") or "")

    def changed(self, path, interface, signal, args):
        return signal == "PropertiesChanged"

    def action(self, request):
        if request["action"] != "profile" or request["value"] not in self.profiles:
            raise ValueError("Unavailable power profile")
        self.bus.set(self.path, self.service, "ActiveProfile", V("s", request["value"]))


class Bus:
    def __init__(self, domain):
        self.conn = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
        self.conn.set_exit_on_close(False)
        self.loop = GLib.MainLoop()
        self.conn.connect("closed", lambda *_: self.loop.quit())
        self.backend = {"network": Network, "bluetooth": Bluetooth, "power": Power}[domain](self)
        self.service = self.backend.service
        self.buffer = b""
        self.timer = 0
        self.busy = False
        self.problem = ""

    def owner(self, name):
        return self.conn.call_sync(DBUS, "/org/freedesktop/DBus", DBUS, "NameHasOwner",
                                   V("(s)", (name,)), None, FLAGS, 1200, None).unpack()[0]

    def call(self, path, interface, method, args=None):
        return self.conn.call_sync(self.service, path, interface, method, args,
                                   None, FLAGS, 2000, None).unpack()

    def properties(self, path, interface):
        return self.call(path, PROPS, "GetAll", V("(s)", (interface,)))[0]

    def set(self, path, interface, key, value):
        self.send(path, PROPS, "Set", V("(ssv)", (interface, key, value)))

    def send(self, path, interface, method, args=None):
        self.busy = True
        self.conn.call(self.service, path, interface, method, args, None,
                       FLAGS | Gio.DBusCallFlags.ALLOW_INTERACTIVE_AUTHORIZATION,
                       45000, None, self.finished)

    def finished(self, conn, result):
        self.busy = False
        try:
            conn.call_finish(result)
        except GLib.Error as error:
            self.problem = self.reason(error)
        self.refresh()

    @staticmethod
    def reason(error):
        name = Gio.DBusError.get_remote_error(error) or ""
        if any(x in name for x in ("AccessDenied", "NotAuthorized", "PermissionDenied")):
            return "denied"
        if "Authentication" in name or "Secrets" in name:
            return "auth"
        return "failed"

    def output(self):
        self.timer = 0
        try:
            if self.owner(self.service):
                data = dict(available=True, **self.backend.snapshot())
            else:
                data = dict(available=False)
        except (GLib.Error, KeyError, ValueError, TypeError):
            data = dict(available=False)
            self.problem = "failed"
        print(json.dumps(dict(data, busy=self.busy, error=self.problem)), flush=True)
        return False

    def refresh(self):
        if not self.timer:
            self.timer = GLib.timeout_add(160, self.output)

    def changed(self, conn, sender, path, interface, name, args):
        if interface == DBUS or self.backend.changed(path, interface, name, args.unpack()):
            self.refresh()

    def receive(self, fd, condition):
        data = os.read(fd, 8192)
        if not data or len(self.buffer) > 8192:
            self.loop.quit()
            return False
        self.buffer += data
        while b"\n" in self.buffer:
            line, self.buffer = self.buffer.split(b"\n", 1)
            if self.busy:
                continue
            self.problem = ""
            try:
                self.backend.action(json.loads(line))
            except GLib.Error as error:
                self.problem = self.reason(error)
            except (TypeError, ValueError, KeyError):
                self.problem = "failed"
            self.refresh()
        return True

    def stop(self):
        self.loop.quit()
        return False

    def run(self):
        self.conn.signal_subscribe(self.service, None, None, None, None, Gio.DBusSignalFlags.NONE,
                                   self.changed)
        self.conn.signal_subscribe(DBUS, DBUS, "NameOwnerChanged", None, self.service,
                                   Gio.DBusSignalFlags.NONE, self.changed)
        GLib.io_add_watch(0, GLib.PRIORITY_DEFAULT, GLib.IO_IN | GLib.IO_HUP, self.receive)
        watch_signal(GLib.PRIORITY_HIGH, signal.SIGTERM, self.stop)
        try:
            self.output()
            self.loop.run()
        finally:
            if isinstance(self.backend, Bluetooth):
                self.backend.release()


if __name__ == "__main__":
    if os.environ.get("KUON_PREVIEW") != "0" or os.geteuid() == 0:
        sys.exit(1)
    try:
        Bus(sys.argv[1]).run()
    except (GLib.Error, KeyError, BrokenPipeError):
        sys.exit(1)
