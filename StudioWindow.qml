import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.sdk
import qs as Shell

PluginWindow {
    id: window
    layer: "overlay"
    keyboardFocus: true
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: Math.max(1,Math.min((screen ? screen.width : 1280)-plugin.s(24),plugin.s(896)))
    implicitHeight: Math.max(1,Math.min((screen ? screen.height : 800)-plugin.s(36),plugin.s(746)))
    mask: Region { item: editor; radius: Math.round(window.plugin.s(22)) }
    Component.onCompleted: {
        const target=plugin.shell?.focusedScreen || Shell.Compositor.focusedScreen();
        if (target) screen=target;
    }
    StudioEditor {
        id: editor
        anchors.fill: parent
        plugin: window.plugin
        screen: window.screen
        onClosed: window.plugin.windows.close("studio")
    }
}
