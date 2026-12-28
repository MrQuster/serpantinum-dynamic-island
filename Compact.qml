pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.sdk
import qs.reusables

RowLayout {
    id: row
    required property var plugin
    required property var m
    required property string outputName
    property bool splitAgent: false
    required property bool showTrack
    required property bool showBars
    required property bool atBottom
    required property int ms
    readonly property bool controls: m.option("compactStyle") === "controls"
    readonly property bool crowded: (m.aiVisible || m.hasFiles) && width < u(340)
    readonly property bool coverVisible: m.option("showCover") && showTrack && width >= u(210)
    readonly property bool showMeter: showBars && !controls && width >= u(220)
    signal reveal()
    signal idleClick(bool doubleClick)
    function u(n) { return Math.round(plugin.s(n)); }
    spacing: u(8)

    WheelStepper {
        id: volumeSteps
        onStepped: delta => {
            if (!row.m.audioAllowed || !row.plugin.audio) return;
            const audio = row.plugin.audio;
            const limit = Math.max(1, audio.volume);
            audio.setVolume(Math.max(0, Math.min(limit, audio.volume + delta * 0.05)));
        }
    }
    WheelStepper {
        id: trackSteps
        onStepped: delta => {
            if (trackDelay.running) return;
            if (delta < 0) row.m.nextTrack();
            else row.m.previousTrack();
            trackDelay.restart();
        }
    }
    WheelHandler {
        enabled: row.visible && row.showTrack && row.m.option("gestures")
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        orientation: Qt.Vertical | Qt.Horizontal
        onWheel: event => {
            // The folded layer has no keyboard focus. Use the dominant axis
            // so that a diagonal swipe never adjusts both music and volume.
            const delta = event.angleDelta;
            if (Math.abs(delta.x) > Math.abs(delta.y)) {
                volumeSteps.reset();
                trackSteps.feed(delta.x);
            } else {
                trackSteps.reset();
                volumeSteps.feed(delta.y);
            }
        }
    }
    Timer { id: trackDelay; interval: 300 }
    TapHandler {
        enabled: row.visible && row.showTrack && row.m.option("gestures")
        acceptedButtons: Qt.MiddleButton
        onTapped: row.m.togglePlayback()
    }
    Item {
        id: titleArea
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        implicitHeight: row.u(row.controls ? 38 : 34)
        Accessible.role: Accessible.Button
        Accessible.name: row.m.tr(row.showTrack || row.m.resumePlayer ? "expand" : "chat") + " · " + compactTitle.text
        Accessible.onPressAction: { row.m.panelOutput = row.outputName; row.m.show(); }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: row.coverVisible ? 0 : row.u(7)
            spacing: row.u(10)
            Cover {
                visible: row.coverVisible
                plugin: row.plugin
                url: visible && row.visible ? row.m.cover : ""
                Layout.preferredWidth: titleArea.implicitHeight
                Layout.preferredHeight: Layout.preferredWidth
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 0
                PluginText {
                    id: compactTitle
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    font.pixelSize: row.u(13)
                    font.weight: Font.DemiBold
                    color: row.m.foreground
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    text: row.showTrack ? row.m.title || row.m.sourceName : "Dynamic Island"
                    onTextChanged: if (visible && row.ms) trackFlip.restart()
                    ParallelAnimation {
                        id: trackFlip
                        NumberAnimation { target: compactTitle; property: "opacity"; from: 0.25; to: 1; duration: row.ms; easing.type: Easing.OutQuad }
                        NumberAnimation { target: titleShift; property: "y"; from: row.u(4); to: 0; duration: row.ms; easing.type: Easing.OutCubic }
                    }
                    transform: Translate { id: titleShift }
                }
                PluginText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    font.pixelSize: row.u(11)
                    textFormat: Text.PlainText
                    color: row.m.secondary
                    elide: Text.ElideRight
                    visible: row.showTrack
                    text: row.m.subtitle
                }
            }
        }
        Rectangle {
            visible: row.showTrack && row.m.showProgress
            height: Math.max(1, row.u(1.5))
            anchors.left: parent.left
            anchors.leftMargin: row.coverVisible ? titleArea.implicitHeight + row.u(10) : row.u(7)
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: -row.u(2)
            radius: height / 2
            color: row.plugin.theme.surface1
            Rectangle {
                height: parent.height
                radius: parent.radius
                color: row.m.tint
                width: parent.width * Math.max(0, Math.min(1, row.m.position / Math.max(row.m.duration, 1)))
            }
        }
        MouseArea {
            id: compactExpand
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (!row.showTrack) row.idleClick(false);
                else {
                    row.m.panelOutput = row.outputName;
                    row.m.show();
                }
            }
            onDoubleClicked: if (!row.showTrack) row.idleClick(true)
        }
    }

    AgentBadge {
        outputName: row.outputName
        m: row.m
        visible: row.m.aiVisible && !row.splitAgent
    }
    FileBadge {
        id: fileCounter
        plugin: row.plugin
        visible: row.m.hasFiles
        onShowShelf: row.reveal()
    }
    SpectrumBars {
        plugin: row.plugin
        active: row.showBars && row.width >= row.u(270) && (row.controls || !row.m.canToggle)
        visible: active
        Layout.preferredHeight: row.u(24)
    }
    AbstractButton {
        id: compactPlay
        readonly property bool meter: row.showMeter && !hovered && !pressed
        hoverEnabled: true
        visible: row.showTrack && row.m.canToggle
        Accessible.name: row.m.tr(row.m.playing ? "pause" : "play")
        implicitWidth: row.u(row.controls ? 32 : Math.max(36, row.showMeter ? row.m.option("barsCount") * 5 + 6 : 36))
        implicitHeight: row.u(32)
        padding: 0
        background: Rectangle {
            radius: height / 2
            color: row.controls ? row.m.accent : compactPlay.hovered ? row.plugin.theme.surface0 : "transparent"
        }
        contentItem: Item {
            SpectrumBars {
                plugin: row.plugin
                anchors.centerIn: parent
                height: row.u(25)
                active: compactPlay.meter && row.m.canToggle
                opacity: compactPlay.meter ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Math.round(row.ms * 0.45) } }
            }
            PluginIcon {
                anchors.centerIn: parent
                font.pixelSize: row.u(19)
                text: row.m.playing ? "󰏤" : "󰐊"
                color: row.controls ? row.plugin.theme.crust : compactPlay.hovered ? row.plugin.theme.text : row.m.tint
                opacity: compactPlay.meter ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: Math.round(row.ms * 0.45) } }
            }
        }
        scale: pressed && row.ms ? 0.88 : 1
        Behavior on scale { NumberAnimation { duration: Math.round(row.ms * 0.5); easing.type: Easing.OutQuad } }
        onClicked: row.m.togglePlayback()
        HoverHandler { cursorShape: Qt.PointingHandCursor }
    }
    IconAction {
        id: idleGear
        plugin: row.plugin
        visible: !row.showTrack
        label: row.m.tr("settings")
        icon: "󰒓"
        size: row.u(28)
        onClicked: {
            row.m.panelOutput = row.outputName;
            row.m.preferencesOpen = true;
            row.m.expanded = true;
        }
    }
    IconAction {
        id: compactArrow
        visible: (row.controls && !row.crowded && row.width >= row.u(270)) || !row.showTrack
        plugin: row.plugin
        label: row.m.tr(row.showTrack || row.m.resumePlayer ? "expand" : "chat")
        icon: !row.showTrack && !row.m.resumePlayer ? "󰚩" : row.atBottom ? "󰅃" : "󰅀"
        size: row.u(28)
        onClicked: { row.m.panelOutput = row.outputName; row.m.show(); }
    }
}
