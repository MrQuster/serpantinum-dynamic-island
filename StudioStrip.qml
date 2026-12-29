pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs as Shell
import qs.sdk
import "Studio.js" as Design
import "Options.js" as Options

Item {
    id: strip
    required property var m
    required property var d
    required property string group
    property bool previewOnly: false
    readonly property int ms: d.customMotion ? d.speed : Options.motionMs(api)
    property bool interactive: false
    property bool monitorAudio: true
    readonly property var api: m.plugin
    readonly property var bt: m.clock.devices[0]
    readonly property color ink: d.fg || api.theme.text
    readonly property color colorKey: d.highlight || api.theme[m.option("accent")]
    readonly property bool playing: m.playerPanel
    readonly property var list: d.parts.filter(p => (!m.aiOff || p.key!=="agent") && p.group === group && (p.mode === "always" || (p.mode === "auto" && present(p.key))))
    signal reorder(int from, int to)
    signal activate(string part)
    function u(n) {
        return Math.round(api.s(n));
    }
    function present(k) {
        switch (k) {
        case "clock":
            return !playing && m.option("idleClock");
        case "music":
            return playing;
        case "visualizer":
            return playing && m.option("spectrum") && m.playing && m.audioAllowed;
        case "agent":
            return m.aiVisible;
        case "timer":
            return m.clock.active;
        case "charge":
            return !!bt;
        case "files":
            return m.hasFiles;
        default:
            return true;
        }
    }
    function label(k) {
        switch (k) {
        case "clock":
            return Shell.DateTime.timeShort;
        case "date":
            return Shell.DateTime.now.toLocaleDateString(m.dateLocale(), "dd MMM");
        case "music":
            return playing ? m.title || m.sourceName : "—";
        case "agent":
            return m.aiVisible ? (m.ai.feedback ? m.ai.feedbackName : m.ai.name(m.ai.primary,true)) : m.tr("chat");
        case "timer":
            return m.clock.label;
        case "charge":
            return bt ? bt.charge || bt.name : "—";
        case "files":
            return String(m.hasFiles ? m.files.length : 0);
        default:
            return "";
        }
    }
    implicitWidth: Math.max(u(26), line.implicitWidth)
    implicitHeight: u(Math.max(26, d.compactHeight - 14))
    clip: true
    PluginIcon {
        anchors.centerIn: parent
        visible: !strip.list.length && strip.group === "center"
        text: "󰍡"
        color: strip.ink
    }
    RowLayout {
        id: line
        anchors.centerIn: parent
        width: Math.min(parent.width, implicitWidth)
        height: parent.height
        spacing: strip.u(strip.d.spacing)
        Repeater {
            id: tiles
            model: strip.list
            delegate: Item {
                id: tile
                required property var modelData
                required property int index
                readonly property string key: modelData.key
                readonly property bool song: key === "music"
                readonly property bool spectrum: key === "visualizer"
                Layout.fillHeight: true
                Layout.minimumWidth: 0
                implicitWidth: song ? strip.u(149) : spectrum ? strip.u(46) : content.implicitWidth
                clip: !drag.drag.active
                z: drag.drag.active ? 4 : 0
                Row {
                    id: content
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: strip.u(5)
                    BrandIcon {
                        visible: tile.key==="agent"
                        brand: strip.m.ai.feedback ? strip.m.ai.feedbackBrand : strip.m.ai.brand(strip.m.ai.primary || strip.m.ai.provider)
                        ink: strip.ink
                        size: strip.u(strip.d.iconSize)
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    PluginIcon {
                        visible: tile.key!=="agent" && !tile.spectrum && tile.key !== "clock" && tile.key !== "date" && !art.visible
                        text: Design.icons[tile.key] || ""
                        font.pixelSize: strip.u(strip.d.iconSize)
                        color: strip.colorKey
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Cover {
                        id: art
                        plugin: strip.api
                        ms: strip.ms
                        visible: tile.song && strip.playing && !!strip.m.cover && strip.m.option("showCover")
                        width: strip.u(Math.min(34, strip.d.compactHeight - 16))
                        height: width
                        url: visible ? strip.m.cover : ""
                    }
                    Column {
                        visible: !tile.spectrum
                        anchors.verticalCenter: parent.verticalCenter
                        PluginText {
                            id: caption
                            width: tile.song ? strip.u(105) : implicitWidth
                            text: strip.label(tile.key)
                            textFormat: Text.PlainText
                            font.pixelSize: strip.u(strip.d.fontSize)
                            font.weight: Font.DemiBold
                            color: strip.ink
                            elide: Text.ElideRight
                            onTextChanged: if (tile.song && strip.d.trackFlip && strip.visible && strip.ms)
                                flip.restart()
                            NumberAnimation {
                                id: flip
                                onStopped: caption.opacity=1
                                target: caption
                                property: "opacity"
                                from: 0.2
                                to: 1
                                duration: strip.ms
                            }
                        }
                        PluginText {
                            visible: tile.song && strip.d.compactHeight >= 44
                            text: strip.playing ? strip.m.subtitle : ""
                            textFormat: Text.PlainText
                            font.pixelSize: strip.u(Math.max(10, strip.d.fontSize - 2))
                            color: strip.ink
                            opacity: 0.72
                            width: strip.u(105)
                            elide: Text.ElideRight
                        }
                    }
                }
                Loader {
                    active: tile.spectrum && strip.visible && strip.ms>0
                    anchors.centerIn: parent
                    sourceComponent: SpectrumBars {
                        plugin: strip.api
                        height: strip.u(22)
                        passive: strip.previewOnly
                        tint: strip.colorKey
                        active: strip.monitorAudio && strip.ms>0 && strip.m.audioAllowed && strip.m.playing
                    }
                }
                Rectangle {
                    visible: tile.song && strip.playing && strip.m.showProgress
                    anchors.bottom: parent.bottom
                    height: Math.max(1,strip.u(2))
                    width: parent.width
                    radius: height/2
                    color: strip.api.theme.surface1
                    Rectangle {
                        width: parent.width * Math.min(1,strip.m.position/Math.max(1,strip.m.duration))
                        height: parent.height
                        radius: parent.radius
                        color: strip.colorKey
                    }
                }
                MouseArea {
                    id: drag
                    anchors.fill: parent
                    enabled: strip.interactive
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    drag.target: content
                    drag.axis: Drag.XAxis
                    drag.threshold: strip.u(4)
                    preventStealing: true
                    onCanceled: content.x = 0
                    onReleased: mouse => {
                        const pt = mapToItem(line, mouse.x, mouse.y);
                        content.x = 0;
                        const item = tiles.itemAt(tile.index);
                        if (!item)
                            return;
                        let n = 0;
                        for (let j = 1; j < tiles.count; ++j)
                            if (pt.x >= tiles.itemAt(j).x - line.spacing / 2)
                                n = j;
                        const rows = strip.d.parts;
                        if (n !== tile.index)
                            strip.reorder(rows.findIndex(p => p.key === tile.key), rows.findIndex(p => p.key === strip.list[n].key));
                    }
                }
                TapHandler {
                    enabled: !strip.previewOnly && !strip.interactive && strip.group !== "center"
                    onTapped: strip.activate(tile.key)
                }
            }
        }
    }
}
