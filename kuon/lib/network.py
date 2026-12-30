"""NetworkManager object paths stay private. Never request stored Wi-Fi secrets."""

from gi.repository import GLib

NM = "org.freedesktop.NetworkManager"
ROOT = "/org/freedesktop/NetworkManager"
DEVICE = NM + ".Device"
WIFI = DEVICE + ".Wireless"
AP = NM + ".AccessPoint"
V = GLib.Variant


def security(ap):
    flags = ap.get("WpaFlags", 0) | ap.get("RsnFlags", 0)
    if flags & 0x400:
        return "sae"
    if flags & 0x100:
        return "wpa-psk"
    if not flags and not (ap.get("Flags", 0) & 1):
        return "open"
    return "agent"


def connection(wifi, ssid=b"", method="open", secret=""):
    kind = "802-11-wireless" if wifi else "802-3-ethernet"
    props = {"connection": {"type": V("s", kind), "autoconnect": V("b", False)}}
    if wifi:
        props[kind] = {"ssid": V("ay", ssid)}
        if method != "open":
            if method not in ("sae", "wpa-psk") or not secret or "\0" in secret:
                raise ValueError("Unsupported authentication")
            props[kind + "-security"] = {
                "key-mgmt": V("s", method), "psk": V("s", secret),
                "psk-flags": V("u", 2)  # NM_SETTING_SECRET_FLAG_NOT_SAVED
            }
    return props


class Network:
    service = NM

    def __init__(self, bus):
        self.bus = bus
        self.aps = {}
        self.profiles = {}
        self.devices = {}
        self.rescan = True

    def changed(self, path, interface, signal, args):
        if signal in ("AccessPointAdded", "AccessPointRemoved", "DeviceAdded", "DeviceRemoved"):
            self.rescan = True
        if signal == "PropertiesChanged":
            kind, values, _ = args
            if kind == AP:
                if "Strength" in values and path in self.aps:
                    self.aps[path]["Strength"] = values["Strength"]
                    return True
                return False
            if kind == WIFI and ("LastScan" in values or "AccessPoints" in values):
                self.rescan = True
            if kind == DEVICE and values.get("State") == 120:
                self.bus.problem = "failed"
            return kind in (NM, DEVICE, WIFI, DEVICE + ".Wired")
        return self.rescan

    def profiles_for(self, available):
        result = {}
        for path in available:
            if path not in self.profiles:
                try:
                    data, = self.bus.call(path, NM + ".Settings.Connection", "GetSettings")
                    self.profiles[path] = bytes(data.get("802-11-wireless", {}).get("ssid", []))
                except GLib.Error:
                    continue
            result[self.profiles[path]] = path
        return result

    def networks(self, path, props, available):
        saved = self.profiles_for(available)
        if self.rescan or path not in self.devices:
            for item in props.get("AccessPoints", []):
                if item not in self.aps:
                    try:
                        self.aps[item] = self.bus.properties(item, AP)
                    except GLib.Error:
                        continue  # AP disappeared between the two calls
        rows = {}
        for item in props.get("AccessPoints", []):
            ap = self.aps.get(item)
            if not ap or not ap.get("Ssid"):
                continue
            raw = bytes(ap["Ssid"])
            method = security(ap)
            key = (raw, method)
            entry = dict(path=item, ssid=raw.decode("utf-8", errors="replace"),
                         signal=ap.get("Strength", 0), security=method, known=raw in saved,
                         active=item == props.get("ActiveAccessPoint"))
            if (key not in rows or entry["active"]
                    or not rows[key]["active"] and entry["signal"] > rows[key]["signal"]):
                rows[key] = entry
        return sorted(rows.values(), key=lambda a: (not a["active"], -a["signal"]))

    def snapshot(self):
        info = self.bus.properties(ROOT, NM)
        devices = {}
        live = set()
        for path in info.get("Devices", []):
            data = self.bus.properties(path, DEVICE)
            kind = data.get("DeviceType")
            if kind not in (1, 2):
                continue
            state = data.get("State", 0)
            row = dict(path=path, wifi=kind == 2, name=data.get("Interface", ""),
                       connected=state == 100, pending=40 <= state <= 90 or state == 110,
                       managed=data.get("Managed", False), ip="", networks=[])
            available = data.get("AvailableConnections", [])
            if kind == 2:
                props = self.bus.properties(path, WIFI)
                live.update(props.get("AccessPoints", []))
                row["networks"] = self.networks(path, props, available)
            else:
                row["link"] = self.bus.properties(path, DEVICE + ".Wired").get("Carrier", False)
            if row["connected"] and data.get("Ip4Config", "/") != "/":
                try:
                    ip = self.bus.properties(data["Ip4Config"], NM + ".IP4Config")
                    row["ip"] = ", ".join(a["address"] for a in ip.get("AddressData", []))
                except GLib.Error:
                    pass
            devices[path] = row
        self.devices = devices
        self.rescan = False
        self.aps = {k: v for k, v in self.aps.items() if k in live}
        return dict(devices=list(devices.values()), wireless=info.get("WirelessEnabled", False),
                    hardware=info.get("WirelessHardwareEnabled", False),
                    enabled=info.get("NetworkingEnabled", False))

    def action(self, request):
        name = request["action"]
        if name == "radio":
            return self.bus.set(ROOT, NM, "WirelessEnabled", V("b", request["value"]))
        path = request["device"]
        dev = self.devices[path]
        if name == "scan" and dev["wifi"]:
            self.rescan = True
            return self.bus.send(path, WIFI, "RequestScan", V("(a{sv})", ({},)))
        if name == "disconnect":
            return self.bus.send(path, DEVICE, "Disconnect")
        if name != "connect":
            raise ValueError("Unknown network action")
        available = self.bus.properties(path, DEVICE).get("AvailableConnections", [])
        if dev["wifi"]:
            obj = request["ap"]
            if not any(row["path"] == obj for row in dev["networks"]):
                raise ValueError("AP expired")
            ap = self.bus.properties(obj, AP)
            raw = bytes(ap["Ssid"])
            if raw != bytes(self.aps[obj]["Ssid"]) or security(ap) != security(self.aps[obj]):
                raise ValueError("AP changed")
            saved = self.profiles_for(available).get(raw)
            if not saved:
                settings = connection(True, raw, security(ap), request.get("secret", ""))
        else:
            obj = "/"
            saved = next(iter(available), None)
            settings = connection(False)
        if saved:
            return self.bus.send(ROOT, NM, "ActivateConnection", V("(ooo)", (saved, path, obj)))
        # Volatile connections disappear on disconnect. No password files or argv.
        params = V("(a{sa{sv}}ooa{sv})", (settings, path, obj, {"persist": V("s", "volatile")}))
        return self.bus.send(ROOT, NM, "AddAndActivateConnection2", params)
