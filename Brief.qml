pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.sdk

RowLayout {
    id: brief
    required property var plugin
    required property var m
    required property int ms
    function u(n) { return Math.round(plugin.s(n)); }
    property string kind: ""
    property string message: ""
    readonly property bool volume: kind === "volume"
    function sync() {
        if (!m.hud.kind) return;
        kind = m.hud.kind;
        message = m.hud.label;
    }
    Component.onCompleted: sync()
    Connections {
        target: brief.m.hud
        function onKindChanged() { brief.sync(); }
        function onLabelChanged() { brief.sync(); }
    }
    spacing: u(10)
    PluginIcon {
        color: brief.m.tint
        text: brief.kind === "lock" ? "󰌌" : brief.kind === "download" ? (brief.m.hud.finished ? "󰄬" : "󰇚") :
            !brief.volume ? "󰂚" : brief.m.muted ? "󰝟" : brief.m.volumePercent > 60 ? "󰕾" : "󰖀"
        font.pixelSize: brief.u(20)
    }
    Rectangle {
        visible: brief.volume && !brief.m.muted
        Layout.fillWidth: true
        implicitHeight: brief.u(6)
        radius: height / 2
        color: brief.m.black ? "#353538" : brief.plugin.theme.surface1
        Rectangle {
            height: parent.height
            radius: parent.radius
            width: parent.width * Math.min(1, Math.max(0, brief.m.volumePercent / 100))
            color: brief.m.volumePercent > 100 ? brief.plugin.theme.peach : brief.m.tint
            Behavior on width { NumberAnimation { duration: Math.min(110, brief.ms); easing.type: Easing.OutCubic } }
        }
    }
    PluginText {
        Layout.fillWidth: !brief.volume || brief.m.muted
        textFormat: Text.PlainText
        elide: brief.kind === "download" ? Text.ElideMiddle : Text.ElideRight
        text: !brief.volume ? brief.message :
            brief.m.muted ? brief.plugin.t("muted") : brief.m.volumePercent + "%"
        color: brief.m.foreground
        font.pixelSize: brief.u(12)
        font.weight: Font.DemiBold
    }
}
