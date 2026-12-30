"""Small Wayland gamma client. One connection owns the ramps while night light is on."""

import array
import ctypes as c
import os
import select
import signal
import sys

P, U, S, I = c.c_void_p, c.c_uint32, c.c_char_p, c.c_int


class Message(c.Structure):
    _fields_ = [("name", S), ("signature", S), ("types", c.POINTER(P))]


class Interface(c.Structure):
    _fields_ = [("name", S), ("version", I), ("method_count", I),
                ("methods", c.POINTER(Message)), ("event_count", I), ("events", c.POINTER(Message))]


def ramps(size, level):
    if not 2 <= size <= 65536 or level not in (1, 2, 3):
        raise ValueError("Unsupported gamma ramp")
    gains = (1., 1. - .06 * level, 1. - .145 * level)
    return array.array("H", (round(65535 * g * i / (size - 1))
                             for g in gains for i in range(size))).tobytes()


class Gamma:
    def __init__(self):
        lib = c.CDLL("libwayland-client.so.0")

        def function(name, result, *args):
            fn = getattr(lib, name)
            fn.argtypes, fn.restype = args, result
            return fn

        self.call = function("wl_proxy_marshal_flags", P, P, U, P, U, U)
        self.listen = function("wl_proxy_add_listener", I, P, P, P)
        self.sync = function("wl_display_roundtrip", I, P)
        self.dispatch = function("wl_display_dispatch", I, P)
        self.fd = function("wl_display_get_fd", I, P)
        self.close = function("wl_display_disconnect", None, P)
        self.output = Interface.in_dll(lib, "wl_output_interface")
        self.registry = Interface.in_dll(lib, "wl_registry_interface")
        self.control = Interface(b"zwlr_gamma_control_v1", 1, 2,
            (Message*2)(Message(b"set_gamma", b"h", None), Message(b"destroy", b"", None)), 2,
            (Message*2)(Message(b"gamma_size", b"u", None), Message(b"failed", b"", None)))
        types = (P*2)(c.addressof(self.control), c.addressof(self.output))
        self.manager = Interface(b"zwlr_gamma_control_manager_v1", 1, 2,
            (Message*2)(Message(b"get_gamma_control", b"no", types),
                        Message(b"destroy", b"", None)), 0, None)
        self.listeners = []
        self.globals = {}
        self.sizes = {}
        self.failed = False
        self.display = function("wl_display_connect", P, S)(None)
        if not self.display:
            raise OSError("No Wayland display")

    def listener(self, proxy, *events):
        callbacks = [c.CFUNCTYPE(None, P, P, *args)(fn) for fn, *args in events]
        entries = (P*len(events))(*(c.cast(fn, P) for fn in callbacks))
        self.listeners.append((entries, callbacks))
        if not proxy or self.listen(proxy, entries, None) != 0:
            raise OSError("Cannot listen to Wayland resource")

    def roundtrip(self):
        if self.sync(self.display) < 0 or self.failed:
            raise OSError("Gamma control unavailable")

    def open(self):
        def added(_, proxy, name, kind, version):
            if kind in (self.output.name, self.manager.name):
                self.globals[name] = kind

        def removed(_, proxy, name):
            if name in self.globals:
                self.failed = True

        def size(_, proxy, length):
            self.sizes[proxy] = length

        def failed(_, proxy):
            self.failed = True

        registry = self.call(self.display, 1, c.byref(self.registry), 1, 0, None)
        self.listener(registry, (added, U, S, U), (removed, U))
        self.roundtrip()

        def bind(interface):
            return [self.call(registry, 0, c.byref(interface), 1, 0,
                              U(name), S(kind), U(1), None)
                    for name, kind in self.globals.items() if kind == interface.name]

        managers, outputs = bind(self.manager), bind(self.output)
        if not managers or not outputs or not all(managers + outputs):
            raise OSError("No gamma manager")
        for output in outputs:
            control = self.call(managers[0], 0, c.byref(self.control), 1, 0, None, P(output))
            self.listener(control, (size, U), (failed,))
        self.roundtrip()
        if len(self.sizes) != len(outputs) or any(not 2 <= n <= 65536 for n in self.sizes.values()):
            raise OSError("No gamma table")

    def set(self, level):
        for proxy, size in self.sizes.items():
            with os.fdopen(os.memfd_create("kuon-gamma"), "wb") as file:
                file.write(ramps(size, level))
                file.seek(0)
                self.call(proxy, 0, None, 1, 0, I(file.fileno()))
        self.roundtrip()

    def run(self, level):
        try:
            self.open()
            if not level:
                return
            self.set(level)
            signal.alarm(0)
            print("active", flush=True)
            fd = self.fd(self.display)
            while not self.failed:
                ready = select.select([fd, 0], [], [])[0]
                if 0 in ready:
                    return
                if self.dispatch(self.display) < 0:
                    break
            raise OSError("Gamma control lost")
        finally:
            # Destroying the control restores the compositor's normal ramps.
            for proxy in self.sizes:
                self.call(proxy, 1, None, 1, 1)
            self.sync(self.display)
            self.close(self.display)


if __name__ == "__main__":
    if os.environ.get("KUON_PREVIEW") != "0" or os.geteuid() == 0:
        sys.exit(1)
    try:
        signal.alarm(5)
        Gamma().run(int(sys.argv[1]))
    except (OSError, ValueError, IndexError):
        sys.exit(1)
