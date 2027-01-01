"""No compositor required. All payloads here are synthetic."""

import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "kuon/lib"))
import clipboard
import desktop
import personal
import session


class Clipboard(unittest.TestCase):
    def test_consent_defaults_off_and_survives_login(self):
        with tempfile.TemporaryDirectory() as temp:
            p = Path(temp) / "settings.json"
            mode = p.with_name("clipboard.json")
            session.initialize(p)
            self.assertEqual(desktop.clipboard_mode(p), "off")
            self.assertFalse(mode.exists())
            for status in ("on", "paused", "off"):
                result = personal.save(p, "clipboard", status)
                self.assertEqual(result["desktop"]["clipboard"], status)
                self.assertEqual(json.loads(mode.read_bytes()), {"mode": status})
                session.initialize(p)
                self.assertEqual(desktop.clipboard_mode(p), status)
            for bad in (True, "active", None, {"mode": "on"}):
                with self.assertRaises(ValueError):
                    personal.save(p, "clipboard", bad)
            for raw in ("invalid", '{"mode":"on","unknown":true}', '{"mode":1}', "[]", " " * 150):
                mode.write_text(raw)
                self.assertEqual(desktop.clipboard_mode(p), "off")
            mode.unlink()
            mode.symlink_to(p)
            self.assertEqual(desktop.clipboard_mode(p), "off")
            with self.assertRaises(ValueError):
                personal.save(p, "clipboard", "on")

    def test_sensitive_offer_vetoes_every_text_format(self):
        types = ["TEXT", "UTF8_STRING", "text/plain", "text/plain; charset=UTF-8"]
        self.assertEqual(clipboard.text_type(types), types[-1])
        self.assertIsNone(clipboard.text_type(["application/octet-stream"]))
        for private in ("x-kde-passwordManagerHint", "x-kde-onlyReplaceEmpty", "application/x-keepassxc",
                        "application/x-sensitive", "org.nspasteboard.ConcealedType", "text/uri-list",
                        "image/png", "x-special/gnome-copied-files", "application/x-secret"):
            self.assertIsNone(clipboard.text_type([*types, private]))
            self.assertIsNone(clipboard.text_type([private, *types]))

    def test_utf8_boundaries_and_malformed_data(self):
        for payload in ("строка\n😺\n".encode(), b" \t", b"abc\x00", b"\xff", b"x" * 65536, b"x" * 65537):
            with tempfile.TemporaryFile() as f:
                f.write(payload)
                f.seek(0)
                result = clipboard.read_text(f.fileno())
                if len(payload) == 65536 or payload.startswith(b"\xd1"):
                    self.assertEqual(result, payload.decode())
                else:
                    self.assertIsNone(result)

    def test_does_not_request_ineligible_or_preexisting_data(self):
        # Offers are server objects. Announce a secret *after* a plain text
        # MIME type, then a valid one after the subscription sync callback.
        key = clipboard.UINT.pack
        messages = []
        for n in (51, 52, 53):
            messages.extend([(6, 0, key(n)), (n, 0, clipboard.string(b"text/plain"))])
            if n == 52:
                messages.append((n, 0, clipboard.string(b"x-kde-passwordManagerHint")))
            messages.append((6, 1, key(n)))
            if n == 51:
                messages.append((7, 0, key(0)))
        sock = object()
        with (patch.object(clipboard, "request") as request,
              patch.object(clipboard, "events", return_value=messages),
              patch.object(clipboard, "receive", return_value="sample") as receive,
              patch("builtins.print") as output):
            clipboard.listen(sock)
            receive.assert_called_once_with(sock, 53, "text/plain")
            self.assertEqual([call.args[1] for call in request.call_args_list if call.args[2] == 1],
                             [1, 51, 52, 53])
            self.assertEqual(output.call_count, 2)
            self.assertEqual(json.loads(output.call_args.args[0]), {"text": "sample"})
