pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../services"

Rectangle {
    id: paper
    required property string choice
    property bool small: false
    property string fit: Prefs.desktop.fit || "cover"
    property int dim: Prefs.desktop.wallpaperDim || 0
    readonly property bool ready: classic || photo.status === Image.Ready
    readonly property bool error: photo.status === Image.Error
    readonly property bool classic: choice === "higan" || choice === "grid"
    readonly property bool photograph: ["mist", "city", "ridge"].includes(choice)
    color: "#0d090e"
    clip: true

    Image {
        id: photo
        anchors.fill: parent
        asynchronous: true
        autoTransform: true
        retainWhileLoading: !paper.small
        cache: paper.small
        sourceSize: paper.small ? Qt.size(360, 220)
            : Qt.size(Math.ceil(width * Screen.devicePixelRatio), Math.ceil(height * Screen.devicePixelRatio))
        source: paper.photograph ? "../assets/" + paper.choice + ".jpg"
              : paper.choice === "custom" ? Prefs.customImage : Prefs.wallUrl(paper.choice)
        fillMode: paper.fit === "contain" ? Image.PreserveAspectFit
                  : paper.fit === "stretch" ? Image.Stretch : Image.PreserveAspectCrop
        opacity: paper.choice === "mist" ? 0.70 : 1
    }
    // A quiet tint at the panel edges for the bundled photographs.
    // Local pictures keep their own colours.
    Rectangle {
        visible: paper.photograph
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#72100c14" }
            GradientStop { position: 0.44; color: "#40231320" }
            GradientStop { position: 1; color: "#26150610" }
        }
    }
    Rectangle {
        visible: paper.photograph
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#77120d16" }
            GradientStop { position: 0.34; color: "#160d0b10" }
            GradientStop { position: 0.70; color: "#0d14090e" }
            GradientStop { position: 1; color: "#a30b080e" }
        }
    }
    // A photograph needs none of the archive grid, portrait or wordmark.
    Loader {
        anchors.fill: parent
        active: paper.classic
        sourceComponent: ArchivePaper { choice: paper.choice; small: paper.small }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: paper.dim / 100
        visible: opacity > 0
    }
}
