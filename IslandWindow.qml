import QtQuick
import Quickshell.Wayland
import qs.sdk

// PluginWindow normally requests OnDemand focus. A keyboard shortcut has
// no pointer press, so reserve the keyboard for that editor until it closes.
PluginWindow {
    id: window
    property bool shortcutFocus: false
    WlrLayershell.keyboardFocus: !window.keyboardFocus ? WlrKeyboardFocus.None
        : window.shortcutFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
}
