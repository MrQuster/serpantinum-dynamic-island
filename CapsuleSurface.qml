import QtQuick
import qs.reusables

Item {
    id: surface
    required property var design
    required property color fill
    required property real radius
    Loader {
        anchors.fill: parent
        active: surface.design.frost > 0 && surface.visible
        sourceComponent: WallpaperBlur {
            radius: surface.radius
            standalone: true
            alwaysOn: true
            blurStrength: surface.design.frost / 60
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: surface.radius
        color: Qt.alpha(surface.fill, surface.design.opacity / 100)
    }
}
