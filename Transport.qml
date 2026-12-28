import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.sdk
import "Players.js" as Players

ColumnLayout {
    id: panel
    required property var plugin
    required property var m
    function u(n) { return Math.round(plugin.s(n)); }
    readonly property bool controls: m.canToggle || m.seekable || !!(m.target && (m.target.canGoPrevious || m.target.canGoNext))
    spacing: u(8)

    RowLayout {
        Layout.fillWidth: true
        spacing: panel.u(10)
        visible: panel.m.duration > 0
        PluginText {
            text: Players.time(timeline.pressed ? timeline.value : panel.m.position)
            font.pixelSize: panel.u(11)
            color: panel.m.foreground
            Layout.minimumWidth: panel.u(29)
        }
        Slider {
            id: timeline
            Layout.fillWidth: true
            implicitHeight: panel.u(24)
            leftPadding: panel.u(5)
            rightPadding: leftPadding
            from: 0
            to: Math.max(1, panel.m.duration)
            enabled: panel.m.seekable
            Accessible.name: panel.plugin.t("seek")
            property var initialPlayer: null
            property string initialTrack: ""
            property real pendingValue: 0
            property bool changedDuringDrag: false
            objectName: "islandTimeline"
            Binding {
                target: timeline
                property: "value"
                value: Players.position(panel.m.position, panel.m.duration)
                when: !timeline.pressed
                restoreMode: Binding.RestoreNone
            }
            onPressedChanged: {
                if (pressed) {
                    initialPlayer = panel.m.target;
                    initialTrack = Players.trackKey(initialPlayer);
                    pendingValue = value;
                    changedDuringDrag = false;
                } else {
                    const target = initialPlayer;
                    const key = initialTrack;
                    const requested = pendingValue;
                    const changed = changedDuringDrag;
                    initialPlayer = null;
                    initialTrack = "";
                    changedDuringDrag = false;
                    if (changed && enabled && target && target === panel.m.target && key === Players.trackKey(target))
                        panel.m.seek(requested);
                }
            }
            onMoved: {
                if (pressed) {
                    pendingValue = value;
                    changedDuringDrag = true;
                } else if (enabled && panel.m.target) {
                    // Native slider keyboard/wheel moves never set pressed.
                    panel.m.seek(value);
                }
            }
            background: Rectangle {
                x: timeline.leftPadding
                width: timeline.availableWidth
                height: panel.u(5)
                y: (timeline.height - height) / 2
                radius: height / 2
                color: panel.plugin.theme.surface1
                Rectangle {
                    width: parent.width * timeline.visualPosition
                    height: parent.height
                    radius: parent.radius
                    color: panel.m.tint
                }
            }
            handle: Rectangle {
                visible: timeline.enabled
                width: panel.u(timeline.pressed ? 14 : 10)
                height: width
                radius: width / 2
                x: timeline.leftPadding + timeline.visualPosition * timeline.availableWidth - width / 2
                y: (timeline.height - height) / 2
                color: panel.plugin.theme.text
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
        }
        PluginText {
            text: Players.time(panel.m.duration)
            color: panel.m.secondary
            font.pixelSize: panel.u(11)
        }
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        visible: panel.controls
        spacing: panel.u(panel.width < panel.u(330) ? 5 : 14)
        PluginButton {
            id: backButton
            visible: panel.m.seekable && panel.width >= panel.u(310)
            text: "−" + panel.m.seekStep + " " + panel.plugin.t("sec")
            horizontalPadding: panel.u(9)
            cornerRadius: panel.u(16)
            accentColor: panel.plugin.theme.surface0
            textColor: panel.plugin.theme.text
            Accessible.role: Accessible.Button
            Accessible.name: panel.plugin.t("back").arg(panel.m.seekStep)
            Accessible.onPressAction: clicked()
            onClicked: panel.m.seek(panel.m.position - panel.m.seekStep)
        }
        IconAction {
            id: previousButton
            plugin: panel.plugin
            label: panel.plugin.t("previous")
            icon: "󰒮"
            size: panel.u(38)
            enabled: !!(panel.m.target && panel.m.target.canGoPrevious)
            onClicked: panel.m.previousTrack()
        }
        IconAction {
            id: playButton
            plugin: panel.plugin
            primary: true
            size: panel.u(50)
            icon: panel.m.playing ? "󰏤" : "󰐊"
            label: panel.plugin.t(panel.m.playing ? "pause" : "play")
            enabled: panel.m.canToggle
            onClicked: panel.m.togglePlayback()
        }
        IconAction {
            id: nextButton
            plugin: panel.plugin
            label: panel.plugin.t("next")
            icon: "󰒭"
            size: panel.u(38)
            enabled: !!(panel.m.target && panel.m.target.canGoNext)
            onClicked: panel.m.nextTrack()
        }
        PluginButton {
            id: forwardButton
            visible: panel.m.seekable && panel.width >= panel.u(310)
            text: "+" + panel.m.seekStep + " " + panel.plugin.t("sec")
            horizontalPadding: panel.u(9)
            cornerRadius: panel.u(16)
            accentColor: panel.plugin.theme.surface0
            textColor: panel.plugin.theme.text
            Accessible.role: Accessible.Button
            Accessible.name: panel.plugin.t("forward").arg(panel.m.seekStep)
            Accessible.onPressAction: clicked()
            onClicked: panel.m.seek(panel.m.position + panel.m.seekStep)
        }
    }
    PluginText {
        visible: !panel.controls
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        text: panel.plugin.t("readOnly")
        color: panel.m.secondary
        font.pixelSize: panel.u(12)
    }
}
