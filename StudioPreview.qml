pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.sdk
import "Studio.js" as Design
import "Native.js" as Native
import "Options.js" as Options

Rectangle {
    id: preview
    required property var studio
    readonly property var d: m.visualDesign(studio.draft)
    readonly property var theme: studio.theme
    readonly property var m: studio.m
    readonly property bool music: m.playerPanel
    readonly property bool showTask: m.hud.primary(!!m.live.first)==="tasks" && d.tabs.some(t=>t.key==="tasks" && t.mode!=="off")
    readonly property int ms: d.customMotion ? d.speed : Options.motionMs(studio.plugin)
    readonly property bool map: studio.section === "display"
    readonly property bool expanded: studio.expandedPreview && !map
    readonly property color accent: d.highlight || theme[m.option("accent")]
    readonly property color ink: d.fg || theme.text
    readonly property color bg: d.bg || theme[m.inheritTheme ? "base" : m.option("background")]
    readonly property var tabs: Design.availableTabs(d,m.tabState,m.retainedTab)
    readonly property string home: Design.landing(d,tabs,m.tabState.playing)
    readonly property bool wide: (d.customSize ? d.panelWidth :
        Math.max(home==="player" ? 396 : 448,m.option("islandWidth"))) - 2*d.panelPadding >= 420
    function u(n) {
        return studio.u(n);
    }
    color: theme.mantle
    radius: u(16)
    clip: true
    Canvas {
        anchors.fill: parent
        property color dot: preview.theme.surface1
        onDotChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            c.fillStyle = dot;
            for (let x = 12; x < width; x += 20)
                for (let y = 12; y < height; y += 20)
                    c.fillRect(x, y, 1.6, 1.6);
        }
    }
    RowLayout {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: preview.u(11)
        PluginText {
            Layout.fillWidth: true
            text: preview.studio.t(preview.map ? "placement" : "livePreview")
            color: preview.theme.subtext0
            font.pixelSize: preview.u(12)
            elide: Text.ElideRight
        }
        PluginButton {
            visible: !preview.map
            icon: preview.expanded ? "󰅀" : "󰅃"
            text: preview.studio.t(preview.expanded ? "compactView" : "expandedView")
            onClicked: preview.studio.expandedPreview = !preview.studio.expandedPreview
        }
    }
    Item {
        id: scene
        anchors.fill: parent
        anchors.margins: preview.u(12)
        anchors.topMargin: preview.u(46)
        readonly property var monitor: Quickshell.screens.find(s => s.name === preview.studio.output) || preview.studio.screen
        readonly property real sw: monitor ? monitor.width : 1280
        readonly property real sh: monitor ? monitor.height : 800
        Repeater {
            model: Design.groups
            delegate: CapsuleSurface {
                id: pod
                required property string modelData
                readonly property bool main: modelData === "center"
                readonly property bool leftSide: modelData === "leftPod"
                readonly property bool open: main && preview.expanded
                readonly property bool activity: main && preview.showTask && (!open || preview.home==="tasks" || !preview.music)
                readonly property bool alert: main && !open && !activity && !!preview.m.hud.kind
                readonly property bool onlyTask: (activity || alert) && !preview.music && !d.designed && !preview.m.hasFiles
                readonly property bool normalTrack: main && !d.designed && preview.music && (!open || !activity)
                readonly property int rowHeight: preview.u(open ? 42 : d.designed || d.customSize ? d.compactHeight : preview.music ? 48 : 34)
                readonly property bool idle: main && !d.designed && !preview.music && !activity && !alert && !preview.m.hasFiles
                readonly property var d: preview.d
                readonly property string side: d.anchor!=="follow" ? d.anchor : preview.m.option("placement")==="followBar" ? Native.placement(preview.m.plugin.shell.barPosition) : preview.m.option("placement")
                readonly property real sx: Math.max(1, scene.width - width) / Math.max(1, scene.sw - (strip.implicitWidth + preview.u(24)))
                readonly property real sy: Math.max(1, scene.height - height) / Math.max(1, scene.sh - preview.u(d.compactHeight))
                readonly property real px: !main ? (leftSide ? d.leftX * pod.sx : scene.width - width - d.rightX * pod.sx) : side.endsWith("Left") ? 0 : side.endsWith("Right") ? scene.width - width : (scene.width - width) / 2
                readonly property real py: !main ? (leftSide ? d.leftY : d.rightY) * pod.sy : side.startsWith("bottom") ? scene.height - height : 0
                design: d
                fill: preview.bg
                readonly property bool shown: main || (!preview.expanded && (d.designed || preview.m.option("splitActivities")) && strip.list.length > 0 && !(preview.showTask && leftSide && !d.designed))
                opacity: shown ? 1 : 0
                visible: opacity > 0
                enabled: shown
                scale: 0.91 + 0.09 * opacity
                Behavior on opacity {
                    enabled: pod.d.animatePods && !preview.map
                    NumberAnimation { duration: preview.ms; easing.type: Easing.OutCubic }
                }
                Behavior on fill { ColorAnimation { duration: Math.min(155, preview.ms) } }
                Behavior on radius { NumberAnimation { duration: Math.min(165, preview.ms); easing.type: Easing.OutCubic } }
                radius: Math.min(height / 2, d.customCorners ? preview.u(d.radius) : preview.m.option("shape") === "theme" ? preview.theme.borderRadius : preview.u(preview.m.option("shape") === "soft" ? 12 : open ? 25 : 32))
                width: Math.min(preview.map ? scene.width * 0.58 : scene.width * (open ? 0.98 : main && d.designed ? 0.6 : main ? 1 : 0.18), main ? preview.u(open ? d.panelWidth : idle ? 112 : onlyTask ? 332 : d.designed || d.customSize ? d.compactWidth : preview.m.option("islandWidth")) : strip.implicitWidth + preview.u(24))
                height: Math.min(scene.height, main ? (onlyTask ? 0 : rowHeight) +
                    (open ? preview.u(46) : 0) + (activity || alert ? preview.u(40) : 0) : preview.u(d.compactHeight))
                x: preview.map ? Math.max(0, Math.min(scene.width - width, px)) : main ? (scene.width - width) / 2 : leftSide ? 0 : scene.width - width
                y: preview.map ? Math.max(0, Math.min(scene.height - height, py)) : (scene.height - height) / 2
                Behavior on width {
                    NumberAnimation {
                        duration: pod.d.customMotion ? pod.d.speed : preview.m.motionMs
                        easing.bezierCurve: Design.timing(pod.d)
                        easing.type: !pod.d.customMotion && preview.m.option("motion")==="shellMotion" ? Easing.OutCubic : Easing.BezierSpline
                    }
                }
                Behavior on height {
                    NumberAnimation {
                        duration: pod.d.customMotion ? pod.d.speed : preview.m.motionMs
                        easing.bezierCurve: Design.timing(pod.d)
                        easing.type: !pod.d.customMotion && preview.m.option("motion")==="shellMotion" ? Easing.OutCubic : Easing.BezierSpline
                    }
                }
                Row {
                    id: tabs
                    opacity: pod.open ? 1 : 0
                    enabled: pod.open
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: Math.min(135,preview.ms); easing.type: Easing.OutQuad } }
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: preview.u(9)
                    spacing: preview.u(4)
                    scale: Math.min(1, (pod.width - preview.u(2*pod.d.panelPadding)) / Math.max(1, implicitWidth))
                    Repeater {
                        id: tabItems
                        model: preview.tabs
                        delegate: Rectangle {
                            id: tab
                            required property var modelData
                            required property int index
                            readonly property bool active: preview.home === modelData.key
                            color: active ? preview.accent : (pod.d.button || preview.theme.surface0)
                            radius: preview.theme.borderRadius
                            height: preview.u(32)
                            width: label.implicitWidth + preview.u(16)
                            transform: Translate {
                                id: offset
                            }
                            z: handle.pressed ? 2 : 0
                            scale: handle.pressed ? 0.955 : handle.containsMouse ? 1.03 : 1
                            Behavior on scale { NumberAnimation { duration: Math.min(155,preview.ms); easing.type: Easing.OutQuint } }
                            Behavior on color { ColorAnimation { duration: Math.min(145,preview.ms) } }
                            Row {
                                id: label
                                spacing: preview.u(4)
                                anchors.centerIn: parent
                                BrandIcon {
                                    id: tabLogo
                                    visible: tab.modelData.key==="chat" && !tab.modelData.icon && preview.m.ai.present
                                    brand: preview.m.ai.brand(preview.m.ai.provider)
                                    ink: tab.active ? preview.theme.crust : preview.ink
                                    size: preview.u(pod.d.iconSize)
                                }
                                PluginIcon {
                                    visible: !tabLogo.visible
                                    text: tab.modelData.icon || Design.icons[tab.modelData.key]
                                    font.pixelSize: preview.u(pod.d.iconSize)
                                    color: tab.active ? preview.theme.crust : preview.ink
                                }
                                PluginText {
                                    visible: Design.tabLabel(pod.d,tab.active,preview.m.hasFiles,preview.wide)
                                    text: tab.modelData.name || preview.studio.t(tab.modelData.key)
                                    font.pixelSize: preview.u(pod.d.fontSize - 1)
                                    color: tab.active ? preview.theme.crust : preview.ink
                                    textFormat: Text.PlainText
                                }
                            }
                            MouseArea {
                                id: handle
                                hoverEnabled: true
                                anchors.fill: parent
                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                property real start
                                onPressed: e => start = mapToItem(tabs, e.x, 0).x
                                onPositionChanged: e => {
                                    if (pressed)
                                        offset.x = mapToItem(tabs, e.x, 0).x - start;
                                }
                                onCanceled: offset.x = 0
                                onReleased: e => {
                                    const x = mapToItem(tabs, e.x, 0).x;
                                    offset.x = 0;
                                    let dest = 0;
                                    for (let j = 1; j < tabItems.count; j++)
                                        if (x >= tabItems.itemAt(j).x)
                                            dest = j;
                                    if (dest !== tab.index)
                                        preview.studio.move("tabs", pod.d.tabs.findIndex(t => t.key === tab.modelData.key), pod.d.tabs.findIndex(t => t.key === preview.tabs[dest].key));
                                    else if (tab.modelData.key !== "notice")
                                        preview.studio.change("home", tab.modelData.key);
                                }
                            }
                        }
                    }
                }
                Loader {
                    active: pod.normalTrack && preview.visible
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (pod.open ? preview.u(46) : 0) + Math.max(0,(pod.rowHeight-height)/2)
                    width: Math.max(1,pod.width-preview.u(2*pod.d.compactPadding))
                    height: Math.max(1,Math.min(preview.u(36),pod.rowHeight))
                    sourceComponent: Compact {
                        enabled: false
                        readOnly: true
                        splitAgent: true
                        outputName: preview.studio.output
                        plugin: preview.studio.plugin
                        m: preview.m
                        atBottom: pod.side.startsWith("bottom")
                        showTrack: preview.music
                        showBars: preview.ms>0 && preview.m.playing && preview.m.audioAllowed && preview.m.option("spectrum")
                        ms: preview.ms
                    }
                }
                Brief {
                    visible: pod.alert
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: preview.u(5)
                    width: Math.max(1,pod.width-preview.u(34))
                    height: preview.u(28)
                    m: preview.m
                    plugin: preview.studio.plugin
                    ms: preview.ms
                }
                LiveRow {
                    visible: pod.activity
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: preview.u(5)
                    width: Math.max(1,pod.width-preview.u(34))
                    height: preview.u(28)
                    m: preview.m
                    ms: preview.ms
                    task: preview.m.live.first
                    extra: preview.m.live.rows.length-1
                }
                StudioStrip {
                    id: strip
                    m: preview.m
                    d: pod.d
                    group: pod.modelData
                    previewOnly: true
                    visible: !pod.normalTrack && !pod.onlyTask
                    interactive: !preview.map && pod.d.designed
                    anchors.centerIn: parent
                    property real verticalInset: (pod.open ? preview.u(21) : 0) - (pod.activity || pod.alert ? preview.u(20) : 0)
                    anchors.verticalCenterOffset: verticalInset
                    Behavior on verticalInset { NumberAnimation { duration: preview.ms; easing.type: Easing.OutCubic } }
                    width: Math.max(1, pod.width - preview.u(2*(pod.open ? pod.d.panelPadding : pod.d.compactPadding)))
                    height: Math.max(1, Math.min(implicitHeight, pod.height - (pod.open ? preview.u(44) : 0)))
                    onReorder: (a, b) => preview.studio.move("parts", a, b)
                }

            }
        }
    }
}
