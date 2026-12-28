import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.sdk
import qs as Shell

// PluginWindow normally requests OnDemand focus. A keyboard shortcut has
// no pointer press, so reserve the keyboard for that editor until it closes.
PluginWindow {
    id: window
    property bool shortcutFocus: false
    property bool dismissOnOtherScreen: false
    signal outsidePressed()

    // Sway can leave a mapped top-layer surface behind a fullscreen app
    // after promoting it. Map the surface again with the new layer.
    function remap() { visible = true; }
    onLayerChanged: {
        if (!Shell.Compositor.isFullscreenOn(window.screen)) return;
        visible = false;
        Qt.callLater(remap);
    }

    // The focused output handles outside clicks on its own surface. On
    // other outputs, catch the first click even over a fullscreen client.
    PluginWindow {
        plugin: window.plugin
        screen: window.screen
        visible: window.dismissOnOtherScreen
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        layer: "overlay"
        WlrLayershell.namespace: "serpantinum-plugin-dynamic-island-dismiss"
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: window.outsidePressed()
        }
    }

    WlrLayershell.keyboardFocus: !window.keyboardFocus ? WlrKeyboardFocus.None
        : window.shortcutFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
}
