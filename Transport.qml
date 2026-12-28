import QtQuick
import QtQuick.Layouts
import qs.sdk
import qs.reusables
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
            text: Players.time(timeline.value)
            font.pixelSize: panel.u(11)
            color: panel.m.foreground
            Layout.minimumWidth: panel.u(29)
        }
        WavySeekBar {
            id: timeline
            objectName: "islandTimeline"
            Layout.fillWidth: true
            Layout.preferredHeight: panel.u(22)
            from: 0
            to: Math.max(1, panel.m.duration)
            enabled: panel.m.seekable
            playing: panel.m.playing && panel.m.motionMs > 0
            waveColor: panel.m.tint
            activeFocusOnTab: enabled
            Accessible.role: Accessible.Slider
            Accessible.name: panel.m.tr("seek")
            Accessible.description: Players.time(value) + " / " + Players.time(panel.m.duration)
            Accessible.onIncreaseAction: step(1)
            Accessible.onDecreaseAction: step(-1)
            Keys.onLeftPressed: step(-1)
            Keys.onRightPressed: step(1)
            WheelHandler {
                onWheel: event => {
                    if (event.angleDelta.y) timeline.step(Math.sign(event.angleDelta.y));
                }
            }
            function step(direction) {
                if (enabled && !isDragging) panel.m.seek(value + direction * panel.m.seekStep);
            }

            // WavySeekBar writes value on press and drag. Resume the live
            // position binding on release and commit only to the original track.
            property var initialPlayer: null
            property string initialTrack: ""
            property real pendingValue: -1
            Binding {
                target: timeline
                property: "value"
                value: Players.position(panel.m.position, panel.m.duration)
                when: timeline.visible && !timeline.isDragging
                restoreMode: Binding.RestoreNone
            }
            // MouseArea emits the first moved before pressedChanged.
            // Capture the gesture here so a single click also seeks once.
            onMoved: val => {
                if (pendingValue < 0) {
                    initialPlayer = panel.m.target;
                    initialTrack = Players.trackKey(initialPlayer);
                }
                pendingValue = val;
            }
            onIsDraggingChanged: if (!isDragging) {
                if (enabled && visible && initialPlayer && initialPlayer === panel.m.target
                        && initialTrack === Players.trackKey(initialPlayer) && pendingValue >= 0)
                    panel.m.seek(pendingValue);
                pendingValue = -1;
                initialPlayer = null;
            }
            onEnabledChanged: if (!enabled) initialPlayer = null
            onVisibleChanged: if (!visible) initialPlayer = null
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
            text: "−" + panel.m.seekStep + " " + panel.m.tr("sec")
            horizontalPadding: panel.u(9)
            implicitHeight: panel.u(32)
            textFontSize: panel.u(11)
            cornerRadius: panel.plugin.theme.borderRadius
            accentColor: panel.plugin.theme.surface0
            textColor: panel.plugin.theme.text
            Accessible.role: Accessible.Button
            Accessible.name: panel.m.tr("back").arg(panel.m.seekStep)
            Accessible.onPressAction: clicked()
            onClicked: panel.m.seek(panel.m.position - panel.m.seekStep)
        }
        IconAction {
            id: previousButton
            plugin: panel.plugin
            label: panel.m.tr("previous")
            icon: "󰒮"
            size: panel.u(32)
            iconFontSize: panel.u(11)
            enabled: !!(panel.m.target && panel.m.target.canGoPrevious)
            onClicked: panel.m.previousTrack()
        }
        IconAction {
            id: playButton
            plugin: panel.plugin
            size: panel.u(43)
            iconFontSize: panel.u(15)
            icon: panel.m.playing ? "󰏤" : "󰐊"
            label: panel.m.tr(panel.m.playing ? "pause" : "play")
            enabled: panel.m.canToggle
            onClicked: panel.m.togglePlayback()
        }
        IconAction {
            id: nextButton
            plugin: panel.plugin
            label: panel.m.tr("next")
            icon: "󰒭"
            size: panel.u(32)
            iconFontSize: panel.u(11)
            enabled: !!(panel.m.target && panel.m.target.canGoNext)
            onClicked: panel.m.nextTrack()
        }
        PluginButton {
            id: forwardButton
            visible: panel.m.seekable && panel.width >= panel.u(310)
            text: "+" + panel.m.seekStep + " " + panel.m.tr("sec")
            horizontalPadding: panel.u(9)
            implicitHeight: panel.u(32)
            textFontSize: panel.u(11)
            cornerRadius: panel.plugin.theme.borderRadius
            accentColor: panel.plugin.theme.surface0
            textColor: panel.plugin.theme.text
            Accessible.role: Accessible.Button
            Accessible.name: panel.m.tr("forward").arg(panel.m.seekStep)
            Accessible.onPressAction: clicked()
            onClicked: panel.m.seek(panel.m.position + panel.m.seekStep)
        }
    }
    PluginText {
        visible: !panel.controls
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        text: panel.m.tr("readOnly")
        color: panel.m.secondary
        font.pixelSize: panel.u(12)
    }
}
