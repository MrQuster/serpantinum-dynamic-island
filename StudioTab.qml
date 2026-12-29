import QtQuick
import QtQuick.Layouts
import qs.sdk

// Use the SDK's press, hover and sound. Keep the label and the layout
// anchored while the active tab changes colour and settles into place.
PluginButton {
    id: tab
    required property bool selected
    required property int duration
    required property var theme
    required property color highlight
    Layout.fillWidth: true
    Layout.preferredWidth: 1
    Layout.minimumWidth: 0
    accentColor: selected ? highlight : theme.surface0
    textColor: selected ? theme.crust : theme.text
    Behavior on textColor {
        enabled: tab.duration > 0
        ColorAnimation { duration: Math.min(130, tab.duration); easing.type: Easing.OutQuad }
    }
    scale: selected ? 1 : 0.975
    Behavior on scale {
        enabled: tab.duration > 0
        NumberAnimation { duration: Math.min(230, tab.duration); easing.type: Easing.OutQuint }
    }
    Accessible.role: Accessible.PageTab
    Accessible.name: text
    Accessible.selected: selected
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()
}
