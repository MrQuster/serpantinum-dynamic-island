pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.sdk

ColumnLayout {
    id: picker
    required property var m
    required property string selected
    required property string stage
    required property string prompt
    signal choose(string mode)
    signal dismiss()
    readonly property var theme: m.plugin.theme
    readonly property bool warning: stage === "confirm" || stage === "remember"
    function u(n) { return Math.round(m.plugin.s(n)); }
    spacing: u(6)
    RowLayout {
        Layout.fillWidth: true
        PluginText {
            Layout.fillWidth: true
            text: picker.m.tr(picker.warning ? "access_full" : picker.stage === "ask" ? "accessOnce" : "accessTitle")
            font.weight: Font.DemiBold
            color: picker.warning ? picker.theme.red : picker.m.foreground
        }
        PluginButton {
            objectName: "accessCancel"
            text: picker.m.tr("accessCancel")
            horizontalPadding: picker.u(8)
            accentColor: picker.theme.surface0
            textColor: picker.m.foreground
            onClicked: picker.dismiss()
        }
    }
    Flickable {
        Layout.fillWidth: true
        visible: picker.stage !== "settings" && picker.stage !== "remember"
        implicitHeight: Math.min(picker.u(94), taskText.implicitHeight)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: taskText.implicitHeight
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        PluginText {
            id: taskText
            width: parent.width - picker.u(10)
            text: picker.prompt
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: picker.m.foreground
        }
    }
    Repeater {
        model: picker.warning ? [] : picker.stage === "ask" ? ["chat","auto","full"] : ["chat","ask","auto","full"]
        delegate: PluginButton {
            required property string modelData
            objectName: "access_" + modelData
            readonly property bool chosen: picker.stage === "settings" && picker.selected === modelData
            Layout.fillWidth: true
            text: picker.m.tr("access_" + modelData)
            icon: chosen ? "󰄬" : ""
            accentColor: chosen ? picker.m.accent : picker.theme.surface0
            textColor: chosen ? picker.theme.crust : modelData === "full" ? picker.theme.red : picker.m.foreground
            onClicked: picker.choose(modelData)
        }
    }
    PluginText {
        Layout.fillWidth: true
        text: (picker.stage === "remember" ? picker.m.ai.provider + " · " : "") + picker.m.tr(picker.stage === "remember" ? "persistWarn" : picker.warning ? "accessWarn" : "accessHint")
        color: picker.warning ? picker.m.foreground : picker.m.secondary
        font.pixelSize: picker.u(12)
        wrapMode: Text.Wrap
    }
    PluginButton {
        objectName: "accessApprove"
        Layout.fillWidth: true
        visible: picker.warning
        text: picker.m.tr(picker.stage === "remember" ? "persistYes" : "accessApprove")
        accentColor: picker.theme.red
        textColor: picker.theme.crust
        onClicked: picker.choose("approve")
    }
}
