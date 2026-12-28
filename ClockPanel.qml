pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.sdk

ColumnLayout {
    id: panel
    required property var m
    readonly property var clock: m.clock
    function u(n) { return Math.round(m.plugin.s(n)); }
    spacing: u(10)
    component Action: PluginButton {
        property bool selected: false
        horizontalPadding: panel.u(8)
        accentColor: enabled && selected ? panel.m.accent : panel.m.plugin.theme.surface0
        textColor: !enabled ? panel.m.plugin.theme.subtext0 : selected ? panel.m.plugin.theme.crust : panel.m.foreground
    }
    RowLayout {
        Layout.fillWidth: true
        Repeater {
            model: ["timer", "focus", "stopwatch"]
            Action {
                required property string modelData
                text: panel.m.tr(modelData)
                Layout.fillWidth: true
                selected: panel.clock.mode === modelData
                enabled: !panel.clock.active || selected
                onClicked: if (!selected) panel.clock.select(modelData)
            }
        }
    }
    PluginText {
        Layout.alignment: Qt.AlignHCenter
        text: panel.clock.label
        font.pixelSize: panel.u(38)
        font.features: { "tnum": 1 }
        color: panel.clock.finished ? panel.m.accent : panel.m.foreground
    }
    PluginText {
        Layout.alignment: Qt.AlignHCenter
        visible: panel.clock.mode === "focus" || panel.clock.finished
        text: panel.m.tr(panel.clock.finished ? (panel.clock.resting ? "breakDone" : "timerDone")
              : panel.clock.resting ? "restLabel" : "focusLabel")
        color: panel.m.secondary
    }
    Row {
        Layout.alignment: Qt.AlignHCenter
        visible: !panel.clock.active && panel.clock.mode === "timer"
        spacing: panel.u(6)
        Action { text: "−"; enabled: panel.clock.minutes > 1; onClicked: --panel.clock.minutes }
        Repeater {
            model: [1, 5, 15, 30]
            Action {
                required property int modelData
                text: modelData + " " + panel.m.tr("minutes")
                selected: panel.clock.minutes === modelData
                onClicked: panel.clock.minutes = modelData
            }
        }
        Action { text: "+"; enabled: panel.clock.minutes < 180; onClicked: ++panel.clock.minutes }
    }
    RowLayout {
        Layout.fillWidth: true
        Action {
            Layout.fillWidth: true
            selected: true
            text: panel.m.tr(panel.clock.running ? "pause" : panel.clock.finished && panel.clock.mode === "focus"
                ? (panel.clock.resting ? "focusLabel" : "restLabel") : panel.clock.active && !panel.clock.finished ? "resume" : "start")
            onClicked: panel.clock.toggle()
        }
        Action {
            enabled: panel.clock.active
            text: panel.m.tr("resetTimer")
            onClicked: panel.clock.reset()
        }
    }
    Repeater {
        model: panel.clock.devices
        RowLayout {
            required property var modelData
            Layout.fillWidth: true
            PluginIcon { text: "󰋋"; color: panel.m.accent }
            PluginText { text: parent.modelData.name; textFormat: Text.PlainText; Layout.fillWidth: true; elide: Text.ElideRight }
            PluginText { text: parent.modelData.charge || panel.m.tr("connected"); color: panel.m.secondary }
        }
    }
}
