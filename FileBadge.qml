import QtQuick
import qs.sdk

Rectangle {
    id: badge
    required property var plugin
    property bool compact: false
    signal showShelf()
    implicitHeight: Math.round(plugin.s(compact ? 20 : 26))
    implicitWidth: countLabel.implicitWidth + Math.round(plugin.s(compact ? 4 : 14))
    radius: height / 2
    color: compact ? "transparent" : plugin.theme.surface0
    Accessible.name: plugin.main.tr("files") + " " + plugin.main.files.length
    Accessible.role: Accessible.Button
    Accessible.onPressAction: showShelf()
    Connections {
        target: badge.plugin.main
        function onFilesChanged() { if (badge.plugin.main.motionMs && badge.plugin.main.hasFiles) pop.restart(); }
        function onPinsChanged() { if (badge.plugin.main.motionMs && badge.plugin.main.hasFiles) pop.restart(); }
    }
    SequentialAnimation {
        id: pop
        NumberAnimation { target: badge; property: "scale"; from: 1; to: 1.14; duration: Math.round(badge.plugin.main.motionMs * 0.35); easing.type: Easing.OutQuad }
        NumberAnimation { target: badge; property: "scale"; to: 1; duration: Math.round(badge.plugin.main.motionMs * 0.65); easing.type: Easing.OutBack }
    }
    Row {
        id: countLabel
        anchors.centerIn: parent
        spacing: Math.round(badge.plugin.s(4))
        PluginIcon {
            anchors.verticalCenter: parent.verticalCenter
            text: badge.plugin.main.pins.length ? "󰐃" : "󰈔"
            color: badge.compact ? badge.plugin.main.tint : badge.plugin.main.accent
            font.pixelSize: Math.round(badge.plugin.s(14))
        }
        PluginText {
            anchors.verticalCenter: parent.verticalCenter
            text: String(badge.plugin.main.files.length)
            color: badge.compact ? badge.plugin.main.foreground : badge.plugin.theme.text
            font.pixelSize: Math.round(badge.plugin.s(11))
            font.weight: Font.Bold
        }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: badge.showShelf()
    }
}
