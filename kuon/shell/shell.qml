pragma ComponentBehavior: Bound

import Quickshell
import "services"
import "panel"
import "nimb"
import "capture"

ShellRoot {
    Commands {}
    // Start the event listener on login only with local consent.
    readonly property bool clipboardEnabled: ClipHistory.enabled
    LazyLoader {
        active: !!Ui.capturePhase
        component: Capture {}
    }
    LazyLoader {
        // Only the first login on a compositor without release bindings.
        active: !Prefs.preview && Prefs.controls !== "release" && Quickshell.env("KUON_OFFER_WIN") === "1"
            && Personal.loaded && Prefs.desktop.winMode === "native"
        component: WinOffer {}
    }
    // Restore night light only if enabled by this profile.
    readonly property bool nightLight: Night.level > 0
    Variants {
        model: Quickshell.screens
        Scope {
            id: output
            required property ShellScreen modelData
            Backdrop { screen: output.modelData; outputName: output.modelData.name }
            Taskbar { screen: output.modelData; outputName: output.modelData.name }
            Sheets { screen: output.modelData; outputName: output.modelData.name }
            Nimb {
                screen: output.modelData
                outputName: output.modelData.name
                outputWidth: output.modelData.width
            }
        }
    }
}
