"""Real Gio client and a private D-Bus with small deterministic service fixtures."""

from contextlib import contextmanager
import json
import os
from pathlib import Path
import secrets
import select
import subprocess as sp
import sys
import threading

from gi.repository import Gio, GLib

from nested import REPO, until

sys.path.insert(0, str(REPO / "kuon/lib"))
import hardware as hw
import network as nm

V = GLib.Variant
WLAN = "/test/wlan0"
AP = "/test/wifi"
HCI = "/org/bluez/hci0"
BT = HCI + "/test_device"
PROFILE = hw.Power.services[0]


class Fixtures:
    def __init__(self):
        self.conn = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        self.conn.set_exit_on_close(False)
        self.calls = []
        self.powered = False
        self.discovery = False
        self.secret = secrets.token_hex(8)
        self.psk_ok = False
        self.profile = "balanced"
        self.export("/", "org.freedesktop.DBus.ObjectManager", {"GetManagedObjects": ("", "a{oa{sa{sv}}}")})
        for path in (nm.ROOT, WLAN, AP, HCI, "/" + PROFILE.replace(".", "/")):
            self.export(path, hw.PROPS, {"GetAll": ("s", "a{sv}"), "Set": ("s s v", "")})
        self.export(HCI, hw.ADAPTER, {"StartDiscovery": ("", ""), "StopDiscovery": ("", "")})
        self.export(BT, hw.DEVICE, {"Pair": ("", ""), "Connect": ("", ""), "Disconnect": ("", "")})
        self.export(nm.ROOT, nm.NM, {"AddAndActivateConnection2": ("a{sa{sv}} o o a{sv}", "o o a{sv}")})
        self.export(WLAN, nm.WIFI, {"RequestScan": ("a{sv}", "")})
        self.loop = GLib.MainLoop()
        self.thread = threading.Thread(target=self.loop.run, daemon=True)
        self.thread.start()

    def own(self, name):
        bus = "org.freedesktop.DBus"
        result = self.conn.call_sync(bus, "/org/freedesktop/DBus", bus, "RequestName",
                                     V("(su)", (name, 4)), None, Gio.DBusCallFlags.NONE, 2000, None)
        assert result.unpack() == (1,)

    def export(self, path, iface, methods):
        xml = f'<node><interface name="{iface}">'
        for method, signatures in methods.items():
            xml += f'<method name="{method}">'
            for direction, signature in zip(("in", "out"), signatures):
                for field in signature.split():
                    xml += f'<arg type="{field}" direction="{direction}"/>'
            xml += '</method>'
        info = Gio.DBusNodeInfo.new_for_xml(xml + "</interface></node>")
        self.conn.register_object(path, info.interfaces[0], self.dispatch, None, None)

    def dispatch(self, conn, sender, path, iface, method, params, reply):
        args = params.unpack()
        if method == "GetAll":
            properties = {
                nm.NM: dict(Devices=V("ao", [WLAN]), WirelessEnabled=V("b", True),
                            WirelessHardwareEnabled=V("b", True), NetworkingEnabled=V("b", True)),
                nm.DEVICE: dict(Interface=V("s", "wlan0"), DeviceType=V("u", 2),
                                Managed=V("b", True), State=V("u", 30)),
                nm.WIFI: dict(AccessPoints=V("ao", [AP])),
                nm.AP: dict(Ssid=V("ay", b"Private lab"), Strength=V("y", 67),
                            RsnFlags=V("u", 0x100), Flags=V("u", 1)),
                PROFILE: dict(ActiveProfile=V("s", self.profile), Profiles=V("aa{sv}", [
                    {"Profile": V("s", p)} for p in ("power-saver", "balanced")]))
            }
            reply.return_value(V("(a{sv})", (properties[args[0]],)))
            return
        if method == "GetManagedObjects":
            content = {HCI: {hw.ADAPTER: dict(Powered=V("b", self.powered), Discovering=V("b", self.discovery))},
                       BT: {hw.DEVICE: dict(Adapter=V("o", HCI), Name=V("s", "Test headset"))}}
            reply.return_value(V("(a{oa{sa{sv}}})", (content,)))
            return
        self.calls.append(method)
        if method == "Set":
            if args[0] == hw.ADAPTER:
                self.powered = args[2]
            else:
                self.profile = args[2]
        elif method in ("StartDiscovery", "StopDiscovery"):
            self.discovery = method == "StartDiscovery"
        elif method == "Pair":
            reply.return_dbus_error("org.bluez.Error.AuthenticationFailed", "Agent declined")
            return
        elif method == "AddAndActivateConnection2":
            settings, device, access_point, flags = args
            security = settings["802-11-wireless-security"]
            self.psk_ok = (security["psk"] == self.secret and security["psk-flags"] == 2
                           and flags["persist"] == "volatile" and device == WLAN and access_point == AP)
            reply.return_value(V("(ooa{sv})", ("/test/connection", "/test/active", {})))
            return
        reply.return_value(V("()", ()))


class Client:
    def __init__(self, domain, address):
        self.proc = sp.Popen([sys.executable, "-IB", REPO / "kuon/lib/hardware.py", domain],
                             env=dict(os.environ, DBUS_SYSTEM_BUS_ADDRESS=address, KUON_PREVIEW="0"),
                             stdin=sp.PIPE, stdout=sp.PIPE, stderr=sp.PIPE, text=True)

    def read(self):
        assert select.select([self.proc.stdout], [], [], 5)[0], "No event on private bus"
        line = self.proc.stdout.readline()
        assert line, "Hardware client exited prematurely"
        return json.loads(line)

    def send(self, **request):
        self.proc.stdin.write(json.dumps(request) + "\n")
        self.proc.stdin.flush()
        result = self.read()
        while result["busy"]:
            result = self.read()
        return result

    def close(self):
        self.proc.stdin.close()
        assert self.proc.wait(timeout=4) == 0
        assert not self.proc.stderr.read(), "Unexpected hardware diagnostic"


def check(address):
    services = Fixtures()
    @contextmanager
    def client(domain):
        process = Client(domain, address)
        try:
            yield process
        finally:
            process.close()

    with client("bluetooth") as bt:
        assert not bt.read()["available"]
        services.own(hw.BLUEZ)
        state = bt.read()
        assert state["adapter"] == HCI and not state["enabled"] and not services.calls
        assert bt.send(action="power", value=True)["enabled"]
        assert bt.send(action="pair", device=BT)["error"] == "auth"
        assert not bt.send(action="connect", device=BT)["error"]
        assert not bt.send(action="disconnect", device=BT)["error"]
        assert bt.send(action="discover")["owned"]
        assert services.discovery
    until(lambda: not services.discovery, what="release BlueZ discovery on EOF")
    assert services.calls[-1] == "StopDiscovery"
    with client("network") as wifi:
        assert not wifi.read()["available"]
        services.own(nm.NM)
        row, = wifi.read()["devices"][0]["networks"]
        assert row["signal"] == 67 and row["security"] == "wpa-psk"
        assert not wifi.send(action="scan", device=WLAN)["error"]
        result = wifi.send(action="connect", device=WLAN, ap=AP, secret=services.secret)
        assert services.psk_ok and services.secret not in json.dumps(result)
        assert services.secret.encode() not in Path(f"/proc/{wifi.proc.pid}/cmdline").read_bytes()
        assert wifi.send(action="connect", device=WLAN, ap="/missing")["error"] == "failed"
    services.own(PROFILE)
    with client("power") as power:
        assert power.read()["profiles"] == ["power-saver", "balanced"]
        assert power.send(action="profile", value="performance")["error"] == "failed"
        assert power.send(action="profile", value="power-saver")["current"] == "power-saver"
    services.loop.quit()
    services.thread.join(timeout=2)
    print("PASS  Private D-Bus: absence, discovery cleanup, BlueZ errors, volatile Wi-Fi, profiles")


if __name__ == "__main__":
    assert os.geteuid() != 0
    bus = Gio.TestDBus.new(Gio.TestDBusFlags.NONE)
    bus.up()
    try:
        check(bus.get_bus_address())
    finally:
        bus.stop()
