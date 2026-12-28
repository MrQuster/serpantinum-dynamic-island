import QtQuick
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
            text: Players.time(timeline.effectiveValue)
            font.pixelSize: panel.u(11)
            color: panel.m.foreground
            Layout.minimumWidth: panel.u(29)
        }
        PluginSlider {
            id: timeline
            objectName: "islandTimeline"
            Layout.fillWidth: true
            from: 0
            to: Math.max(1, panel.m.duration)
            enabled: panel.m.seekable
            keyStep: panel.m.seekStep
            accentColor: panel.m.tint
            showValueBubble: false
            action_highlight: activeFocus
            // A double click must not reset media playback to the start.
            defaultValue: effectiveValue
            Accessible.role: Accessible.Slider
            Accessible.name: panel.m.tr("seek")
            Accessible.description: Players.time(effectiveValue) + " / " + Players.time(panel.m.duration)
            Accessible.onIncreaseAction: if (enabled && !isDragging) setValue(value + keyStep, false)
            Accessible.onDecreaseAction: if (enabled && !isDragging) setValue(value - keyStep, false)

            property var initialPlayer: null
            property string initialTrack: ""
            property real pendingValue: -1
            Binding {
                target: timeline
                property: "value"
                value: Players.position(panel.m.position, panel.m.duration)
                when: !timeline.isDragging
                restoreMode: Binding.RestoreNone
            }
            onDragStarted: {
                initialPlayer = panel.m.target;
                initialTrack = Players.trackKey(initialPlayer);
                pendingValue = -1;
            }
            onMoved: value => {
                if (isDragging) pendingValue = value;
                // Wheel events do not emit dragFinished. Keyboard events
                // emit it without a matching dragStarted.
                else if (enabled && panel.m.target) panel.m.seek(value);
            }
            onDragFinished: {
                if (isDragging || !initialPlayer) return;
                const sameTrack = initialPlayer === panel.m.target
                    && initialTrack === Players.trackKey(initialPlayer);
                initialPlayer = null;
                if (enabled && sameTrack && pendingValue >= 0)
                    panel.m.seek(pendingValue);
            }
            function cancelDrag() {
                initialPlayer = null;
                isDragging = false;
            }
            onEnabledChanged: if (!enabled) cancelDrag()
            onVisibleChanged: if (!visible) cancelDrag()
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
            cornerRadius: panel.u(16)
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
            label: panel.m.tr(panel.m.playing ? "pause" : "play")
            enabled: panel.m.canToggle
            onClicked: panel.m.togglePlayback()
        }
        IconAction {
            id: nextButton
            plugin: panel.plugin
            label: panel.m.tr("next")
            icon: "󰒭"
            size: panel.u(38)
            enabled: !!(panel.m.target && panel.m.target.canGoNext)
            onClicked: panel.m.nextTrack()
        }
        PluginButton {
            id: forwardButton
            visible: panel.m.seekable && panel.width >= panel.u(310)
            text: "+" + panel.m.seekStep + " " + panel.m.tr("sec")
            horizontalPadding: panel.u(9)
            cornerRadius: panel.u(16)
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
