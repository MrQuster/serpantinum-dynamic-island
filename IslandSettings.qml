import QtQuick
import QtQuick.Layouts
import qs.sdk

SettingsTab {
    id: tab
    fillPage: true
    Loader {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: tab.plugin ? tab.plugin.s(550) : 550
        active: tab.active && !!tab.plugin?.main && !tab.plugin.main.sessionLocked
        sourceComponent: StudioEditor {
            inlineMode: true
            plugin: tab.plugin
            screen: tab.plugin.shell.focusedScreen
            onClosed: tab.plugin.shell.close("settings")
        }
    }
}
