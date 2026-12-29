pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.sdk

ColumnLayout {
    id: panel
    required property var m
    readonly property var bridge: m.bridge
    function u(n) { return Math.round(m.plugin.s(n)); }
    spacing: u(8)
    component Action: PluginButton {
        horizontalPadding: panel.u(9)
        accentColor: panel.m.plugin.theme.surface0
        textColor: panel.m.foreground
    }
    RowLayout {
        PluginText {
            Layout.fillWidth: true
            text: panel.bridge.current ? panel.bridge.engine.badgeText : "Live Translate"
            color: panel.m.accent
        }
        Action { icon: "󰹑"; text: panel.m.tr("scan"); enabled: !!panel.bridge.handler && !panel.bridge.busy; onClicked: panel.bridge.capture() }
        IconAction {
            plugin: panel.m.plugin
            label: panel.m.tr("remove")
            icon: "󰆴"
            onClicked: { panel.bridge.clear(); editor.clear(); }
        }
    }
    ScrollView {
        id: source
        Layout.fillWidth: true
        Layout.preferredHeight: panel.u(92)
        contentWidth: availableWidth
        clip: true
        TextArea {
            id: editor
            textFormat: TextEdit.PlainText
            wrapMode: TextEdit.Wrap
            selectByMouse: true
            padding: panel.u(10)
            font.family: panel.m.plugin.theme.fontFamily
            font.pixelSize: panel.u(13)
            color: panel.m.foreground
            placeholderTextColor: panel.m.secondary
            placeholderText: panel.m.tr("dropText")
            background: Rectangle { color: panel.m.plugin.theme.surface0; radius: panel.m.plugin.theme.borderRadius }
            text: panel.bridge.input
            onTextChanged: if (text !== panel.bridge.input) {
                if (panel.bridge.current) panel.bridge.engine.resetTranslation();
                panel.bridge.issue = "";
                panel.bridge.input = text;
            }
        }
    }
    PluginText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        color: panel.m.secondary
        visible: text !== ""
        text: !panel.bridge.handler ? panel.m.tr("noTranslator") : panel.bridge.issue ? panel.m.tr(panel.bridge.issue)
              : panel.bridge.busy ? panel.m.tr("busy") : panel.bridge.current ? panel.bridge.engine.errorText : ""
    }
    ScrollView {
        id: result
        visible: !!panel.bridge.result
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(panel.u(144), Math.max(panel.u(36), answer.implicitHeight))
        contentWidth: availableWidth
        clip: true
        TextArea {
            id: answer
            readOnly: true
            selectByMouse: true
            textFormat: TextEdit.PlainText
            wrapMode: TextEdit.Wrap
            text: panel.bridge.result
            font.family: panel.m.plugin.theme.fontFamily
            font.pixelSize: panel.u(14)
            color: panel.m.foreground
            background: null
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Action {
            Layout.fillWidth: true
            icon: "󰗊"
            enabled: !!panel.bridge.handler && !!editor.text.trim() && editor.length <= 32000 && !panel.bridge.busy
            text: panel.m.tr("translate")
            textColor: enabled ? panel.m.plugin.theme.crust : panel.m.plugin.theme.subtext0
            accentColor: enabled ? panel.m.accent : panel.m.plugin.theme.surface0
            onClicked: panel.bridge.translate()
        }
        IconAction {
            plugin: panel.m.plugin
            icon: panel.bridge.done && panel.bridge.engine.copiedFlash ? "󰄬" : "󰆏"
            label: panel.m.tr("copyLabel")
            visible: panel.bridge.done
            onClicked: if (!panel.bridge.engine.copyTranslation()) panel.bridge.issue = "copyFailed"
        }
        Action { visible: panel.m.canOpen("notes"); text: panel.m.tr("notes"); enabled: !!editor.text.trim() && !panel.bridge.busy; onClicked: panel.bridge.note() }
        Action { visible: panel.m.canOpen("chat"); text: panel.m.tr("chat"); enabled: !!editor.text.trim() && !panel.bridge.busy; onClicked: panel.bridge.draft() }
    }
}
