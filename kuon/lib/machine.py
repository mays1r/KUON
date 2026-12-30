"""A small snapshot when a panel requests it, never a polling daemon."""

import getpass
import json
import os
from pathlib import Path
import platform
import re
import shutil
import socket
import subprocess
import sys


def read(path):
    try:
        return Path(path).read_text(errors="replace").strip()
    except OSError:
        return ""


def graphics(drm=Path("/sys/class/drm"), database=Path("/usr/share/hwdata/pci.ids")):
    result = []
    for card in sorted(drm.glob("card[0-9]*")):
        if not card.name[4:].isdigit():
            continue
        vendor = read(card / "device/vendor").removeprefix("0x")
        model = read(card / "device/device").removeprefix("0x")
        driver = card / "device/driver"
        name = driver.resolve().name if driver.exists() else ""
        if vendor and model:
            name = f"{vendor}:{model} {name}".strip()
            try:
                with database.open(errors="replace") as file:
                    company = ""
                    for line in file:
                        if line.startswith(vendor + "  "):
                            company = line[6:].strip()
                        elif company and line.startswith("\t" + model + "  "):
                            name = company + " · " + line[7:].strip()
                            break
                        elif company and line[0] not in ("#", "\t", "\n"):
                            break
            except OSError:
                pass
        if name:
            result.append(name)
    return " / ".join(result)


def notifications(probe=False):
    from gi.repository import Gio, GLib
    try:
        bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)

        def query(interface, method):
            return bus.call_sync("org.freedesktop.Notifications", "/fr/emersion/Mako",
                                 interface, method, None, None,
                                 Gio.DBusCallFlags.NO_AUTO_START, 1200, None).unpack()[0]
        if probe:
            return "ListHistory" in query("org.freedesktop.DBus.Introspectable", "Introspect")
        items = query("fr.emersion.Mako", "ListNotifications") + query("fr.emersion.Mako", "ListHistory")
        return [dict(title=str(item.get("summary", ""))[:180],
                     app=str(item.get("app-name", ""))[:80], body=str(item.get("body", ""))[:500])
                for item in items[:30]]
    except (GLib.Error, IndexError, TypeError):
        return False if probe else None


def hardware():
    cpu = re.search(r"^model name\s*:\s*(.+)", read("/proc/cpuinfo"), re.MULTILINE)
    mem = {key: int(size) for key, size in
           re.findall(r"^(MemTotal|MemAvailable):\s*(\d+)", read("/proc/meminfo"), re.MULTILINE)}
    try:
        distro = platform.freedesktop_os_release().get("PRETTY_NAME")
    except OSError:
        distro = "Linux"
    disk = shutil.disk_usage(Path.home())
    return dict(gpu=graphics(), user=getpass.getuser(), host=socket.gethostname(), distro=distro,
                cpu=cpu[1].strip() if cpu else platform.machine(), kernel=platform.release(),
                model=read("/sys/class/dmi/id/product_name"),
                memory=mem.get("MemTotal"), available=mem.get("MemAvailable"),
                home=disk.total, homeFree=disk.free)


def can_power():
    if os.getenv("KUON_PREVIEW") == "1" or not Path("/run/systemd/system").is_dir():
        return []
    from gi.repository import Gio, GLib
    result = []
    try:
        bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
        for action in ("Reboot", "PowerOff"):
            reply = bus.call_sync("org.freedesktop.login1", "/org/freedesktop/login1",
                                  "org.freedesktop.login1.Manager", "Can" + action, None,
                                  GLib.VariantType.new("(s)"), Gio.DBusCallFlags.NONE, 1000, None)
            if reply.unpack()[0] in ("yes", "challenge"):
                result.append(action.lower())
    except GLib.Error:
        pass
    return result


def backlight():
    if os.getenv("KUON_PREVIEW") == "1" or not shutil.which("brightnessctl"):
        return None
    devices = sorted(Path("/sys/class/backlight").glob("*"))
    for device in devices:
        try:
            maximum = int(read(device / "max_brightness"))
            value = int(read(device / "brightness"))
        except ValueError:
            continue
        if maximum > 0 and (os.access(device / "brightness", os.W_OK)
                            or Path("/run/systemd/seats/seat0").exists()):
            return dict(device=device.name, value=round(100 * value / maximum))
    return None


def adjust(percent):
    device = backlight()
    if not device or not 1 <= percent <= 100:
        raise ValueError("Backlight not available")
    subprocess.run(["brightnessctl", "--quiet", "--class=backlight",
                    "--device=" + device["device"], "set", f"{percent}%"],
                   timeout=3, check=True)
    return backlight()


if __name__ == "__main__":
    try:
        action = sys.argv[1]
        if action == "info":
            print(json.dumps(hardware()))
        elif action == "features":
            print(json.dumps(dict(power=can_power(), backlight=backlight(), inbox=notifications(True))))
        elif action == "notifications":
            print(json.dumps(notifications()))
        elif action == "brightness":
            print(json.dumps(adjust(int(sys.argv[2])) if len(sys.argv) == 3 else backlight()))
        else:
            sys.exit("Unknown action")
    except (ValueError, OSError, subprocess.SubprocessError) as exc:
        sys.exit(str(exc))
