"""Read new Wayland selections into a private shell pipe. No polling or input devices.

Niri implements wlr-data-control. Bind v1 (no primary selection) and inspect
ALL MIME types of the very same offer before requesting any bytes. A separate
wl-paste --list-types after a change could inspect a different selection.
"""

import json
import os
import select
import socket
import stat
import struct
import sys
import time

LIMIT = 64 * 1024
TYPES = ("text/plain;charset=utf-8", "text/plain", "utf8_string", "text", "string")
PRIVATE = ("password", "sensitive", "secret", "concealed", "confidential", "keepass",
           "bitwarden", "1password", "exclude-from-clipboard", "x-kde-onlyreplaceempty",
           "application/x-qt-windows-mime", "text/uri-list", "image/", "x-special/")
MANAGER = b"zwlr_data_control_manager_v1"
UINT = struct.Struct("=I")
HEADER = struct.Struct("=II")


def text_type(offers):
    # x-kde-passwordManagerHint is also used by wl-copy --sensitive.
    types = {mime.lower().replace(" ", ""): mime for mime in offers}
    if any(marker in mime for mime in types for marker in PRIVATE):
        return None
    return next((types[t] for t in TYPES if t in types), None)


def read_text(fd):
    deadline = time.monotonic() + 1
    data = bytearray()
    while len(data) <= LIMIT:
        left = deadline - time.monotonic()
        if left <= 0 or not select.select([fd], [], [], left)[0]:
            break
        chunk = os.read(fd, LIMIT + 1 - len(data))
        if not chunk:
            try:
                value = data.decode("utf-8")
            except UnicodeDecodeError:
                return None
            return value if "\0" not in value and value.strip() else None
        data.extend(chunk)
    return None


def string(value):
    # Wayland strings are length-prefixed, NUL terminated and word aligned.
    return UINT.pack(len(value) + 1) + value + bytes(4 - len(value) % 4)


def request(sock, obj, opcode, body=b"", fd=None):
    data = HEADER.pack(obj, (len(body) + 8) << 16 | opcode) + body
    if fd is None:
        sock.sendall(data)
    elif sock.sendmsg([data], [(socket.SOL_SOCKET, socket.SCM_RIGHTS, UINT.pack(fd))]) != len(data):
        raise OSError("Incomplete request")


def receive(sock, offer, mime):
    r, w = os.pipe()
    try:
        try:
            request(sock, offer, 0, string(mime.encode("ascii")), w)
        finally:
            os.close(w)
        return read_text(r)
    finally:
        os.close(r)


def events(sock):
    # An idle helper also exits immediately if its parent disappears.
    poll = select.poll()
    poll.register(sock, select.POLLIN)
    poll.register(sys.stdout, 0)
    while True:
        if any(fd != sock.fileno() or flags != select.POLLIN for fd, flags in poll.poll()):
            return
        obj, word = HEADER.unpack(sock.recv(8, socket.MSG_WAITALL))
        size, opcode = (word >> 16) - 8, word & 65535
        if size < 0 or size % 4 or (obj == 1 and opcode == 0):
            return
        data = sock.recv(size, socket.MSG_WAITALL) if size else b""
        if len(data) != size:
            return
        yield obj, opcode, data


def listen(sock):
    # Display 1, registry 2, callbacks 3 and 7, manager 4, seat 5, device 6.
    request(sock, 1, 1, UINT.pack(2))
    request(sock, 1, 0, UINT.pack(3))
    globals_ = {}
    ready = False
    offers = {}
    for obj, op, data in events(sock):
        if obj == 2 and op == 0:
            number, length = HEADER.unpack_from(data)
            name = data[8:7 + length]
            if name in (MANAGER, b"wl_seat"):
                globals_.setdefault(name, number)
        elif obj == 3:
            for name, local in ((MANAGER, 4), (b"wl_seat", 5)):
                if name not in globals_:
                    return
                request(sock, 2, 0, UINT.pack(globals_[name]) + string(name) + HEADER.pack(1, local))
            request(sock, 4, 1, HEADER.pack(6, 5))
            request(sock, 1, 0, UINT.pack(7))
        elif obj == 7:
            # Skip the clipboard already present at opt-in, login or resume.
            ready = True
            print('{"ready":true}', flush=True)
        elif obj == 6 and op == 0:
            offers[UINT.unpack(data)[0]] = []
        elif obj in offers and op == 0:
            length = UINT.unpack_from(data)[0]
            types = offers[obj]
            if types is not None:
                if len(types) >= 128 or length > 512:
                    offers[obj] = None  # Never drop just the sensitivity hint.
                else:
                    types.append(data[4:3 + length].decode("ascii", "replace"))
        elif obj == 6 and op == 1:
            offer = UINT.unpack(data)[0]
            if not offer:
                continue
            types = offers.pop(offer)
            mime = text_type(types or []) if ready else None
            text = receive(sock, offer, mime) if mime else None
            request(sock, offer, 1)  # destroy the offer, never the selection
            if text is not None:
                print(json.dumps({"text": text}), flush=True)
                del text
        elif obj == 6 and op == 2:
            return


def main():
    if (os.geteuid() == 0 or os.getenv("XDG_SESSION_DESKTOP") != "kuon"
            or not stat.S_ISFIFO(os.fstat(sys.stdout.fileno()).st_mode)):
        return
    folder = os.path.dirname(os.environ["KUON_PROFILE"])
    fd = os.open(os.path.join(folder, "clipboard.json"), os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    with os.fdopen(fd, "rb") as consent:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_size > 128 or json.load(consent) != {"mode": "on"}:
            return
    with socket.socket(socket.AF_UNIX) as sock:
        sock.connect(os.path.join(os.environ["XDG_RUNTIME_DIR"], os.environ["WAYLAND_DISPLAY"]))
        listen(sock)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, struct.error):
        pass  # No exception details or clipboard content in diagnostics.
    sys.exit(1)  # A stopped reader must not be shown as running.
