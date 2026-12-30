"""XDG application catalog. GIO resolves desktop ID precedence and launch field codes."""

import json
import os
import shutil
import sys

from gi.repository import Gio, GLib

GROUP = "Desktop Entry"


def available(app):
    if not isinstance(app, Gio.DesktopAppInfo) or not app.should_show() or app.get_is_hidden():
        return False
    required = app.get_string("TryExec")
    if required and not shutil.which(required):
        return False
    return bool(app.get_boolean("DBusActivatable") or shutil.which(app.get_executable() or ""))


def entry(app):
    keyfile = GLib.KeyFile()
    keyfile.load_from_file(app.get_filename(), GLib.KeyFileFlags.KEEP_TRANSLATIONS)
    names = {lang: keyfile.get_locale_string(GROUP, "Name", lang + "_" + country)
             for lang, country in (("ru", "RU"), ("en", "US"))}
    return {"id": app.get_id(), **names, "icon": app.get_string("Icon") or "",
            "exe": os.path.basename(app.get_executable() or ""),
            "className": app.get_startup_wm_class() or "",
            "categories": (app.get_categories() or "").split(";")}


def catalog():
    for app in Gio.AppInfo.get_all():
        try:
            if available(app):
                yield entry(app)
        except (GLib.Error, OSError, UnicodeError):
            continue


def run(app_id):
    # Shell-only Qt selections must not change renderer/platform for other apps.
    if os.environ.pop("KUON_QT_SOFTWARE", None) == "1":
        os.environ.pop("QT_QUICK_BACKEND", None)
    if "KUON_PREVIOUS_QPA" in os.environ:
        os.environ["QT_QPA_PLATFORM"] = os.environ.pop("KUON_PREVIOUS_QPA")
    else:
        os.environ.pop("QT_QPA_PLATFORM", None)
    if not app_id.endswith(".desktop") or "/" in app_id:
        raise ValueError("Invalid desktop ID")
    app = Gio.DesktopAppInfo.new(app_id)
    if not available(app):
        raise ValueError(f"Application unavailable: {app_id}")
    if app.get_boolean("Terminal") or app.get_id() == "foot.desktop":
        # Use our Foot palette without changing the user's default terminal.
        keyfile = GLib.KeyFile()
        keyfile.load_from_file(app.get_filename(), GLib.KeyFileFlags.KEEP_TRANSLATIONS)
        command = "kuon-terminal"
        if app.get_boolean("Terminal"):
            command += " -- " + app.get_string("Exec")
        keyfile.set_boolean(GROUP, "Terminal", False)
        keyfile.set_string(GROUP, "Exec", command)
        app = Gio.DesktopAppInfo.new_from_keyfile(keyfile)
    # The short-lived launcher owns QProcess pipes. A graphical child writing
    # to them after launch would get SIGPIPE (e.g. Foot on a Wayland warning).
    with open(os.devnull, "wb") as f:
        os.dup2(f.fileno(), 2)
        os.dup2(f.fileno(), 1)
    if not app or not app.launch([], None):
        raise ValueError(f"Cannot launch {app_id}")


if __name__ == "__main__":
    try:
        if sys.argv[1:] == ["list"]:
            print(json.dumps(list(catalog()), ensure_ascii=False))
        elif sys.argv[1:] == ["browser"]:
            browser = (Gio.AppInfo.get_default_for_uri_scheme("https")
                       or Gio.AppInfo.get_default_for_uri_scheme("http")
                       or Gio.AppInfo.get_default_for_type("text/html", False))
            if not browser or not browser.get_id():
                raise ValueError("No default browser")
            run(browser.get_id())
        elif len(sys.argv) == 3 and sys.argv[1] == "run":
            run(sys.argv[2])
        else:
            raise ValueError("Expected list or run DESKTOP_ID")
    except (ValueError, OSError, GLib.Error) as exc:
        sys.exit(str(exc))
