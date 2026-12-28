import QtQuick
import QtQuick.Controls
import qs.sdk

FocusScope {
    id: button
    required property var plugin
    required property string label
    property string icon: ""
    property bool primary: false
    property int size: Math.round(plugin.s(32))
    property int cornerRadius: size / 2
    property int iconFontSize: Math.round(size * 0.58)
    property color accentColor: primary ? plugin.main.accent : plugin.theme.surface0
    property color textColor: primary ? plugin.theme.crust : plugin.theme.text
    readonly property bool pressed: control.pressed
    signal clicked()
    function activateKey(event) {
        if (!enabled) return;
        event.accepted = true;
        // Holding the key must not confirm a handoff or cancel a new request.
        if (!event.isAutoRepeat) clicked();
    }
    implicitWidth: size
    implicitHeight: size
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: if (enabled) clicked()
    AbstractButton {
        id: control
        anchors.fill: parent
        focus: true
        activeFocusOnTab: false
        Accessible.ignored: true
        hoverEnabled: true
        padding: 0
        onClicked: button.clicked()
        Keys.onReturnPressed: event => button.activateKey(event)
        Keys.onEnterPressed: event => button.activateKey(event)
        scale: pressed && button.plugin.main.motionMs > 0 ? 0.94 : 1
        Behavior on scale {
            enabled: button.plugin.main.motionMs > 0
            NumberAnimation { duration: Math.round(button.plugin.main.motionMs * 0.45); easing.type: Easing.OutQuad }
        }
        background: Rectangle {
            radius: button.cornerRadius
            color: control.hovered && control.enabled ? Qt.lighter(button.accentColor, 1.12) : button.accentColor
            opacity: control.enabled ? 1 : 0.55
            border.width: control.activeFocus ? Math.max(1, Math.round(button.plugin.s(1))) : 0
            border.color: button.plugin.main.accent
        }
        contentItem: Item {
            PluginIcon {
                anchors.centerIn: parent
                text: button.icon
                font.pixelSize: button.iconFontSize
                color: button.textColor
                opacity: control.enabled ? 1 : 0.55
            }
        }
        HoverHandler { cursorShape: control.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
    }
}
