import QtQuick
import QtQuick.Shapes
import "../theme"

Item {
    id: canvas
    required property string name
    property color ink: Theme.text
    property int size: 18
    implicitWidth: size
    implicitHeight: size

    // An original 24-unit set. No dependency on a patched system font.
    function pathFor(key) {
        switch (key) {
        // Original marks for the nine indexed Niri workspaces.
        case "archive1": return "M4 5H15L20 10V20H4Z M15 5V10H20 M8 10H11 M8 15H16";
        case "archive2": return "M3 9L12 4 21 9 12 14Z M3 13L12 18 21 13 M3 17L12 22 21 17";
        case "archive3": return "M6 3H18V21L12 17 6 21Z M9 7H15 M9 11H12";
        case "archive4": return "M12 2L15 9 22 12 15 15 12 22 9 15 2 12 9 9Z";
        case "archive5": return "M3 6H10L12 8H21V20H3Z M4 11H20 M14 16H17";
        case "archive6": return "M3 4H15V16H3Z M9 8H21V20H9Z";
        case "archive7": return "M2 12L8 6H16L22 12 16 18H8Z M12 8L15 12 12 16 9 12Z";
        case "archive8": return "M5 3H19V7L14 12 19 17V21H5V17L10 12 5 7Z M8 7H16 M8 18H16";
        case "archive9": return "M12 2L21 12 12 22 3 12Z M12 7V17 M8 12H16";
        case "archive10": return "M4 3H16L20 7V21H4Z M8 13H16 M12 9V17";
        case "home": return "M3 10L12 3 21 10V21H15V14H9V21H3Z";
        case "panel": return "M3 4H21V20H3Z M3 14H21 M6 17H9 M17 17H18";
        case "motion": return "M3 6H11 M3 12H7 M3 18H11 M11 9L16 12 11 15Z M15 5L22 12 15 19";
        case "bluetooth": return "M5 6L18 17 11 22V2L18 7 5 18";
        case "access": return "M10 4a2 2 0 1 1 4 0a2 2 0 1 1-4 0 M3 8Q12 11 21 8 M12 10V14 M7 21L12 14 17 21";
        case "bell": return "M4 17H20L18 14V10Q18 4 12 4T6 10V14Z M10 20Q12 22 14 20";
        case "mouse": return "M5 10Q5 3 12 3T19 10V14Q19 21 12 21T5 14Z M5 10H19 M12 3V10";
        case "pointer": return "M5 3L20 13 13 14 10 21Z";
        case "update": return "M20 10A8 8 0 0 0 6 6L4 8 M4 3V8H9 M4 14A8 8 0 0 0 18 18L20 16 M15 16H20V21";
        case "search": return "M17 10.5a6.5 6.5 0 1 1-13 0 6.5 6.5 0 1 1 13 0 M15.5 15.5 21 21";
        case "close": return "M5 5 19 19 M19 5 5 19";
        case "arrow": return "M4 12H20M14 6 20 12 14 18";
        case "next": return "M6 5 16 12 6 19Z M19 5V19";
        case "prev": return "M18 5 8 12 18 19Z M5 5V19";
        case "play": return "M6 4 20 12 6 20Z";
        case "pause": return "M7 5H9V19H7Z M15 5H17V19H15Z";
        case "sound": return "M3 9H7L12 5V19L7 15H3Z M16 9Q19 12 16 15 M19 6Q25 12 19 18";
        case "mute": return "M3 9H7L12 5V19L7 15H3Z M16 10 21 15 M21 10 16 15";
        case "wifi": return "M2 8Q12 0 22 8 M5 12Q12 6 19 12 M8 16Q12 12 16 16 M11.5 19H12.5";
        case "offline": return "M2 8Q4 6 6 6M10 4.5Q16 3.5 22 8M5 12Q7 10 10 10 M15 10Q17 10 19 12M8 16Q12 12 16 16 M11.5 19H12.5 M3 3 21 21";
        case "ethernet": return "M3 4H21V16H3Z M12 16V20 M8 20H16 M7 12H10";
        case "battery": return "M2 7H20V17H2Z M22 10V14 M5 10V14 M8 10V14 M11 10V14";
        case "terminal": return "M3 4H21V20H3Z M7 9 10 12 7 15 M13 15H17";
        case "folder": return "M2 6V19H22V8H12L9 5H2Z M2 10H22";
        case "settings": return "M4 6H11M16 6H20 M4 12H7M12 12H20 M4 18H14M19 18H20 M11 4V8H15V4Z M7 10V14H11V10Z M14 16V20H18V16Z";
        case "power": return "M12 2V12 M7 5.5A8.5 8.5 0 1 0 17 5.5";
        case "reboot": return "M20 10A8 8 0 1 0 19 16 M20 4V10H14";
        case "logout": return "M12 3H4V21H12 M10 12H22 M17 7 22 12 17 17";
        case "sun": return "M16.5 12a4.5 4.5 0 1 1-9 0 4.5 4.5 0 1 1 9 0 M2 12H4 M20 12H22 M12 2V4 M12 20V22 M5 5 6.5 6.5 M17.5 17.5 19 19 M5 19 6.5 17.5 M17.5 6.5 19 5";
        case "music": return "M10 18V6L20 4V16 M10 18a3.5 2.5 0 1 1-7 0 3.5 2.5 0 1 1 7 0 M20 16a3.5 2.5 0 1 1-7 0 3.5 2.5 0 1 1 7 0 M10 9 20 7";
        case "wave": return "M2 11V13 M6 8V16 M10 4V20 M14 9V15 M18 6V18 M22 11V13";
        case "pin": return "M12 3 15 9 22 10 17 15 18 22 12 18.5 6 22 7 15 2 10 9 9Z";
        case "check": return "M4 12 10 18 20 6";
        case "image": return "M3 4H21V20H3Z M3 16 9 10 16 17 M14 15 17 12 21 16 M15 8H16";
        case "info": return "M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0 M11 11H12V17 M10 17H14 M12 7V7.5";
        case "keyboard": return "M2 5H22V19H2Z M6 9H6.5 M10 9H10.5 M14 9H14.5 M18 9H18.5 M6 12H6.5 M10 12H10.5 M14 12H14.5 M18 12H18.5 M8 15H16";
        case "globe": return "M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0 M3 12H21 M12 3Q5 12 12 21 M12 3Q19 12 12 21";
        case "clock": return "M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0 M12 6V12L16 14";
        case "grid": return "M3 3H10V10H3Z M14 3H21V10H14Z M3 14H10V21H3Z M14 14H21V21H14Z";
        case "enter": return "M20 5V15H5 M10 10 5 15 10 20";
        case "window": return "M3 4H21V20H3Z M3 9H21 M6 6.5H7";
        case "chevron": return "M6 15 12 9 18 15";
        default: return "";
        }
    }

    Shape {
        width: 24
        height: 24
        anchors.centerIn: parent
        scale: canvas.size / 24
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: ["play", "pause"].includes(canvas.name) ? canvas.ink : "transparent"
            strokeColor: canvas.ink
            strokeWidth: 1.75
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: canvas.pathFor(canvas.name) }
        }
    }
}
