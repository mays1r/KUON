pragma ComponentBehavior: Bound

import Quickshell
import "services"
import "panel"
import "nimb"

ShellRoot {
    Commands {}
    Variants {
        model: Quickshell.screens
        Scope {
            id: output
            required property ShellScreen modelData
            Backdrop { screen: output.modelData }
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
