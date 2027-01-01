import QtQuick
import Quickshell.Wayland
import qs.sdk
import qs as Shell

// PluginWindow normally requests OnDemand focus. A keyboard shortcut has
// no pointer press, so reserve the keyboard for that editor until it closes.
PluginWindow {
    id: window
    property bool shortcutFocus: false

    // Sway can leave a mapped top-layer surface behind a fullscreen app
    // after promoting it. Map the surface again with the new layer.
    function remap() { visible = true; }
    onLayerChanged: {
        if (!(window.plugin?.shell?.isFullscreen(window.screen) ?? Shell.Compositor.isFullscreenOn(window.screen))) return;
        visible = false;
        Qt.callLater(remap);
    }

    WlrLayershell.keyboardFocus: !window.keyboardFocus ? WlrKeyboardFocus.None
        : window.shortcutFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
}
