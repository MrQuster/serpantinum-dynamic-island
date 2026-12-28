import QtQuick
import qs.sdk

FocusScope {
    id: button
    required property var plugin
    required property string label
    property string icon: ""
    property bool primary: false
    property int size: Math.round(plugin.s(32))
    property int cornerRadius: plugin.theme.borderRadius
    property int iconFontSize: Math.round(size / 2)
    property color accentColor: primary ? plugin.main.accent : plugin.theme.surface0
    property color textColor: primary ? plugin.theme.crust : plugin.theme.text
    readonly property bool pressed: control.pressed
    signal clicked()

    implicitWidth: size
    implicitHeight: size
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: if (enabled) clicked()

    // Keep keyboard focus here. A held key must not confirm a handoff or
    // cancel a new request through the SDK button's repeat handling.
    function activateKey(event) {
        if (!enabled) return;
        event.accepted = true;
        if (!event.isAutoRepeat) clicked();
    }
    Keys.onSpacePressed: event => activateKey(event)
    Keys.onReturnPressed: event => activateKey(event)
    Keys.onEnterPressed: event => activateKey(event)

    PluginIconButton {
        id: control
        anchors.fill: parent
        activeFocusOnTab: false
        Accessible.ignored: true
        size: button.size
        cornerRadius: button.cornerRadius
        icon: button.icon
        iconFontSize: button.iconFontSize
        accentColor: button.accentColor
        textColor: button.textColor
        action_highlight: button.activeFocus
        onClicked: button.clicked()
    }
}
