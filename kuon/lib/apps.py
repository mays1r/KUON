"""XDG application catalog. GIO resolves desktop ID precedence and launch field codes."""

import json
import os
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import desktop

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
        command = "kuon-terminal --foot"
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


def preferred(role):
    chosen = desktop.read(Path(os.environ["KUON_PROFILE"]))[role]
    if chosen:
        return chosen
    if role == "terminal":
        return "foot.desktop"
    app = (Gio.AppInfo.get_default_for_type("inode/directory", False) if role == "files"
           else Gio.AppInfo.get_default_for_uri_scheme("https")
           or Gio.AppInfo.get_default_for_uri_scheme("http")
           or Gio.AppInfo.get_default_for_type("text/html", False))
    if app and app.get_id():
        return app.get_id()
    group = "FileManager" if role == "files" else "WebBrowser"
    return next((a["id"] for a in catalog() if group in a["categories"]), "")


def startup():
    # Invoked by Niri's startup hook only, never by opening the settings page.
    if os.environ.get("KUON_PREVIEW") != "0":
        return
    for app_id in desktop.read(Path(os.environ["KUON_PROFILE"]))["startup"]:
        try:
            run(app_id)
        except (ValueError, OSError, GLib.Error):
            continue


if __name__ == "__main__":
    try:
        if sys.argv[1:] == ["list"]:
            print(json.dumps(list(catalog()), ensure_ascii=False))
        elif sys.argv[1:] == ["startup"]:
            startup()
        elif len(sys.argv) == 2 and sys.argv[1] in desktop.ROLES:
            run(preferred(sys.argv[1]))
        elif len(sys.argv) == 3 and sys.argv[1] == "run":
            run(sys.argv[2])
        else:
            raise ValueError("Expected list or run DESKTOP_ID")
    except (ValueError, OSError, GLib.Error) as exc:
        sys.exit(str(exc))
