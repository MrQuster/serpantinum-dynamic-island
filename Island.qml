pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "IslandMetrics.js" as Metrics
import Quickshell
import qs.sdk
import qs as Shell

IslandWindow {
    id: root
    readonly property var m: plugin.main
    readonly property string outputName: screen ? screen.name : ""
    readonly property bool panelHere: {
        const screens = Quickshell.screens;
        const selectedOutput = Metrics.panelOutput(screens, m.panelOutput);
        return !screen || !selectedOutput || outputName === selectedOutput;
    }
    readonly property bool expanded: m.expanded && panelHere && !m.sessionLocked
    readonly property bool configuring: m.preferencesOpen && expanded
    readonly property bool toolsOpen: expanded && !configuring && m.page !== "player"
    readonly property bool incoming: dropZone.containsDrag && !m.dragging && dropZone.enabled
    readonly property bool shelfOpen: m.shelfEnabled && !configuring && (incoming || revealed)
    readonly property bool showTrack: m.playerPanel
    readonly property bool showBars: showTrack && !configuring && !toolsOpen && m.playing && m.audioAllowed && m.option("spectrum")
    readonly property bool brief: !configuring && !!m.hud.kind
    readonly property bool solo: brief && !expanded && !showTrack && !shelfOpen && !m.hasFiles && !m.aiVisible
    readonly property bool activityOnly: !expanded && !showTrack && m.aiVisible
    readonly property bool small: !expanded && !showTrack && !brief && !shelfOpen && !activityOnly
    readonly property bool clockEnabled: !!m.option("idleClock") && !!m.option("idleHandle")
    readonly property bool compact: !expanded && !small && !solo && !activityOnly
    readonly property string placement: m.option("placement")
    readonly property bool bottom: placement.startsWith("bottom")
    readonly property bool left: placement.endsWith("Left")
    readonly property bool right: placement.endsWith("Right")
    readonly property int screenW: screen && screen.width > 0 ? screen.width : u(1024)
    readonly property int screenH: screen && screen.height > 0 ? screen.height : u(768)
    readonly property var metrics: Metrics.bounds(screenW, screenH, plugin.s(1), u(m.option("topGap")))
    readonly property int gap: metrics.gap
    // Never force a minimum greater than a small output's actual size.
    readonly property int available: Math.max(1, metrics.height - 2 * padY - u(8))
    readonly property int maxWidth: metrics.width
    readonly property int panelWidth: Math.min(maxWidth, u(configuring ? 460 : toolsOpen ? Math.max(448, m.option("islandWidth")) : Math.max(396, m.option("islandWidth"))))
    readonly property int compactWidth: Math.min(maxWidth, u(m.option("islandWidth")))
    readonly property int padY: u(expanded ? 13 : compact || activityOnly ? 7 : 6)
    readonly property int primaryHeight: expanded ? panel.height : small ? handle.height : activityOnly ? aiLine.height : compact ? mini.height : 0
    readonly property int infoHeight: brief ? statusLine.height + (solo ? 0 : u(8)) : 0
    readonly property bool split: m.option("splitActivities") && !expanded && !brief && !shelfOpen
    readonly property int railRoom: maxWidth - mainWidth
    readonly property int targetWidth: Math.min(maxWidth, mainWidth + (rail.implicitWidth ? rail.implicitWidth + u(6) : 0))
    readonly property int mainWidth: expanded ? panelWidth : small ? Metrics.boundedWidth(u(m.hasFiles ? 134 : 112), maxWidth)
        : activityOnly && !shelfOpen ? Math.min(maxWidth, u(m.hasFiles ? 302 : 256))
        : solo ? Math.min(maxWidth, u(m.volumeVisible || m.hud.kind === "lock" ? 228 : 332)) : compactWidth
    readonly property int targetHeight: Math.max(1, Math.min(metrics.height, Math.ceil(2 * padY + primaryHeight + infoHeight
        + (shelfOpen ? u(8) + shelf.implicitHeight : 0))))
    readonly property int ms: mounted && !m.sessionLocked ? m.motionMs : 0
    readonly property bool animated: ms > 0
    property bool mounted: false
    property bool revealed: false
    // Arm on the first visit to this output. A shortcut may open the island
    // with the pointer on another screen, including during an earlier timer.
    property bool visited: false
    onExpandedChanged: visited = expanded && hover.hovered
    readonly property var editorFocus: expanded && shell.Window.window ? shell.Window.window.activeFocusItem : null
    readonly property bool canCollapse: expanded && visited && !!m.option("autoCollapse") && !hover.hovered
        && !playerPanel.menuOpen && !press.active && !incoming && !m.dragging && !m.sessionLocked
        && !(editorFocus && editorFocus.inputMethodComposing)
    Timer {
        id: fold
        objectName: "autoCollapseTimer"
        interval: (root.m.option("collapseDelay") || 2) * 1000
        running: root.canCollapse
        onTriggered: {
            if (!root.canCollapse) return;
            root.revealed = false;
            root.m.expanded = false;
        }
    }
    function editing() {
        // Reset the delay without breaking the Timer.running binding.
        if (canCollapse) fold.restart();
    }
    Connections {
        target: root.canCollapse ? root.editorFocus : null
        ignoreUnknownSignals: true
        function onTextEdited() { root.editing(); }
        function onTextChanged() { if (target && target.readOnly === false) root.editing(); }
    }
    function u(n) { return Math.round(plugin.s(n)); }
    onConfiguringChanged: {
        revealed = false;
        if (!configuring && hover.hovered) reveal.restart();
    }
    onToolsOpenChanged: {
        revealed = false;
        if (!toolsOpen && hover.hovered) reveal.restart();
    }
    onIncomingChanged: {
        if (incoming) revealed = true;
        else linger.restart();
    }

    layer: expanded ? "overlay" : "top"
    readonly property bool shortcutOpen: m.expanded && !m.sessionLocked && !m.preferencesOpen
        && !!m.keyboardRequest && (m.page === "chat" || m.page === "notes")
    shortcutFocus: expanded && shortcutOpen
    dismissOnOtherScreen: shortcutOpen && !panelHere
    onOutsidePressed: if (shortcutOpen) m.expanded = false
    exclusiveZone: 0
    keyboardFocus: expanded
    anchors {
        top: root.shortcutFocus || !root.bottom
        bottom: root.shortcutFocus || root.bottom
        left: root.shortcutFocus || root.left
        right: root.shortcutFocus || root.right
    }
    margins {
        top: root.shortcutFocus || root.bottom ? 0 : root.gap
        bottom: !root.shortcutFocus && root.bottom ? root.gap : 0
        left: !root.shortcutFocus && root.left ? root.gap : 0
        right: !root.shortcutFocus && root.right ? root.gap : 0
    }

    // Resizing a centered layer surface moves its origin a frame before Qt
    // receives the new geometry on some compositors. Reserve the usual panel
    // footprint once. Only the visible capsule participates in input.
    readonly property int panelFootprint: u(Math.max(460, m.option("islandWidth")))
    property real reserveHeight: 0
    property size frameSize: Qt.size(0, 0)
    readonly property int corner: m.option("shape") === "theme" ? plugin.theme.borderRadius
        : m.option("shape") === "soft" ? u(12) : u(shelfOpen || expanded || (brief && !solo) ? 25 : 32)
    property real frameCorner: 0
    implicitWidth: animated ? Math.min(maxWidth, Math.max(panelFootprint, targetWidth)) : targetWidth
    implicitHeight: animated ? Math.min(metrics.height, Math.max(u(500), reserveHeight)) : targetHeight
    // Only a shortcut editor owns the keyboard exclusively. Its transparent
    // margins dismiss it on press, including above a fullscreen application.
    Region { id: capsule; item: shell; radius: shell.radius }
    mask: shortcutFocus ? null : capsule
    MouseArea {
        anchors.fill: parent
        enabled: root.shortcutFocus
        acceptedButtons: Qt.AllButtons
        onPressed: mouse => {
            const point = mapToItem(shell, mouse.x, mouse.y);
            if (!shell.contains(point)) root.outsidePressed();
        }
    }
    function snap() {
        resizeMotion.stop();
        frameSize = Qt.size(targetWidth, targetHeight);
        frameCorner = corner;
        reserveHeight = frameSize.height;
    }
    function fit() {
        if (!animated) return;
        const next = Qt.size(targetWidth, targetHeight);
        if (resizeMotion.running && sizeMotion.to === next && cornerMotion.to === corner) return;
        resizeMotion.stop();
        if (frameSize === next && frameCorner === corner) {
            reserveHeight = next.height;
            return;
        }
        reserveHeight = Math.max(reserveHeight, targetHeight);
        // Capture the interpolated size, never the previous destination.
        sizeMotion.from = frameSize;
        sizeMotion.to = next;
        cornerMotion.from = frameCorner;
        cornerMotion.to = corner;
        resizeMotion.start();
    }
    // Let Loaders and layouts settle before sampling both dimensions.
    onTargetWidthChanged: if (animated) Qt.callLater(fit)
    onTargetHeightChanged: if (animated) Qt.callLater(fit)
    onCornerChanged: if (animated) Qt.callLater(fit)
    onAnimatedChanged: if (mounted) snap()
    ParallelAnimation {
        id: resizeMotion
        onFinished: root.reserveHeight = root.frameSize.height
        PropertyAnimation {
            id: sizeMotion
            target: root; property: "frameSize"
            duration: root.ms
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.28, 0.36, 0.18, 1, 1, 1]
        }
        NumberAnimation {
            id: cornerMotion
            target: root; property: "frameCorner"
            duration: root.ms
            easing: sizeMotion.easing
        }
    }
    onPanelHereChanged: Qt.callLater(function() {
        // Do not write the dependency while panelHere's binding is evaluating.
        if (root.panelHere && root.m && root.m.expanded && root.outputName && root.m.panelOutput !== root.outputName)
            root.m.panelOutput = root.outputName;
    })
    Component.onCompleted: Qt.callLater(function() {
        root.snap();
        root.mounted = true;
    })
    // Keep the same pending click when hover replaces the clock with the
    // compact shelf header. Media, badges and buttons still respond at once.
    function idleClick(doubleClick) {
        if (expanded || showTrack || m.sessionLocked) return;
        m.panelOutput = outputName;
        if (!m.option("gestures")) {
            m.show();
        } else if (doubleClick || clockClick.running) {
            clockClick.stop();
            m.showPage("calendar");
        } else {
            clockClick.start();
        }
    }
    Timer {
        id: clockClick
        interval: Qt.styleHints.mouseDoubleClickInterval
        onTriggered: {
            if (!root.m.expanded && !root.m.sessionLocked && !root.showTrack) {
                root.m.panelOutput = root.outputName;
                root.m.show();
            }
        }
    }
    Timer {
        id: reveal
        interval: root.m.option("revealMs")
        onTriggered: if (!clockClick.running && !press.active && hover.hovered && hover.point.position.x < shell.bodyWidth && !root.configuring && !root.toolsOpen && root.m.shelfEnabled) root.revealed = true
    }
    Timer {
        id: linger
        interval: root.m.option("lingerMs")
        onTriggered: if (!hover.hovered && !root.incoming && !root.m.dragging) root.revealed = false
    }
    Connections {
        target: root.m
        function onCommandSerialChanged() {
            if (!root.expanded) return;
            root.visited = hover.hovered;
            if (root.shortcutFocus) Qt.callLater(playerPanel.focusInput);
        }
        function onDraggingChanged() {
            // Native Wayland drags can consume the final pointer leave.
            if (!root.m.dragging) {
                root.revealed = false;
                linger.restart();
            }
        }
        function onShelfEnabledChanged() { root.revealed = false; }
    }

    Rectangle {
        id: shell
        width: root.animated ? Math.min(root.maxWidth, root.frameSize.width) : root.targetWidth
        height: root.animated ? Math.min(root.metrics.height, root.frameSize.height) : root.targetHeight
        readonly property int edgeGap: root.shortcutFocus ? root.gap : 0
        x: root.left ? edgeGap : root.right ? parent.width - width - edgeGap : Math.round((parent.width - width) / 2)
        y: root.bottom ? Math.round(parent.height - height) - edgeGap : edgeGap
        radius: Math.min(width / 2, height / 2, root.animated ? root.frameCorner : root.corner)
        color: "transparent"
        property real extra: rail.implicitWidth > 0 ? rail.implicitWidth + root.u(6) : 0
        Behavior on extra { NumberAnimation { duration: root.ms; easing.type: Easing.OutCubic } }
        readonly property int bodyWidth: Math.max(1, width - extra)
        Rectangle {
            width: shell.bodyWidth
            height: shell.height
            radius: shell.radius
            color: root.configuring ? root.plugin.theme.base : root.m.background
            Behavior on color { ColorAnimation { duration: Math.round(root.ms * 0.75) } }
        }
        ActivityRail {
            id: rail
            m: root.m
            outputName: root.outputName
            anchors.verticalCenter: parent.verticalCenter
            x: shell.bodyWidth + root.u(6)
            showTimer: root.split && root.m.clock.active && root.railRoom >= root.u(110)
            showAgent: root.split && root.showTrack && root.m.aiVisible &&
                root.railRoom >= root.u(42 + (showTimer ? 109 : 0))
            showBattery: root.split && root.m.clock.devices.length > 0 &&
                root.railRoom >= root.u(84 + (showTimer ? 109 : 0) + (showAgent ? 41 : 0))
            opacity: implicitWidth ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Math.round(root.ms * 0.75) } }
        }
        clip: true
        focus: root.expanded
        Keys.onEscapePressed: event => {
            if (!root.expanded) return;
            event.accepted = true;
            if (root.configuring) root.m.back();
            else root.m.togglePanel();
        }
        PointHandler {
            id: press
            acceptedButtons: Qt.AllButtons
        }
        HoverHandler {
            id: hover
            onHoveredChanged: {
                if (hovered) {
                    if (root.expanded) root.visited = true;
                    linger.stop();
                    reveal.restart();
                }
                else { reveal.stop(); linger.restart(); }
            }
        }

        IslandLayer {
            id: handle
            x: Math.round((shell.bodyWidth - width) / 2)
            active: root.small
            ms: root.ms
            inset: root.u(6)
            atBottom: root.bottom
            height: root.u(22)
            width: Math.max(1, Math.min(root.mainWidth - 2, root.u(root.m.hasFiles ? 118 : 96)))
            Accessible.role: Accessible.Button
            Accessible.name: (root.clockEnabled ? clockText.text + " · " : "")
                + root.m.tr(root.m.resumePlayer ? "expand" : "chat")
            Accessible.onPressAction: { root.m.panelOutput = root.outputName; root.m.show(); }
            Row {
                anchors.centerIn: parent
                spacing: root.u(12)
                PluginText {
                    id: clockText
                    objectName: "idleClock"
                    visible: root.clockEnabled
                    anchors.verticalCenter: parent.verticalCenter
                    text: Shell.DateTime.timeShort
                    color: root.m.foreground
                    font.pixelSize: root.u(15)
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                Rectangle {
                    visible: !root.clockEnabled
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.u(34)
                    height: Math.max(2, root.u(4))
                    radius: height / 2
                    color: root.m.secondary
                    opacity: hover.hovered ? 0.92 : 0.48
                    Behavior on opacity { NumberAnimation { duration: Math.round(root.ms * 0.6) } }
                }
                FileBadge {
                    id: smallCounter
                    visible: root.m.hasFiles
                    plugin: root.plugin
                    compact: true
                    anchors.verticalCenter: parent.verticalCenter
                    onShowShelf: root.revealed = true
                }
            }
            MouseArea {
                anchors.fill: parent
                z: -1 // FileBadge remains an independent click target.
                cursorShape: Qt.PointingHandCursor
                onClicked: root.idleClick(false)
                onDoubleClicked: root.idleClick(true)
            }
        }

        IslandLayer {
            id: aiLine
            x: Math.round((shell.bodyWidth - width) / 2)
            active: root.activityOnly
            ms: root.ms
            inset: root.u(7)
            atBottom: root.bottom
            height: root.u(32)
            width: Math.max(1, (root.activityOnly ? root.mainWidth : root.compactWidth) - root.u(20))
            AgentBadge {
                id: activeClient
                outputName: root.outputName
                m: root.m
                full: true
                anchors.left: parent.left
                anchors.right: activeCounter.visible ? activeCounter.left : activityGear.left
                anchors.rightMargin: root.u(6)
                anchors.verticalCenter: parent.verticalCenter
            }
            FileBadge {
                id: activeCounter
                plugin: root.plugin
                visible: root.m.hasFiles
                anchors.right: activityGear.left
                anchors.rightMargin: root.u(6)
                anchors.verticalCenter: parent.verticalCenter
                onShowShelf: root.revealed = true
            }
            IconAction {
                id: activityGear
                plugin: root.plugin
                label: root.m.tr("settings")
                icon: "󰒓"
                size: root.u(28)
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                onClicked: {
                    root.m.panelOutput = root.outputName;
                    root.m.preferencesOpen = true;
                    root.m.expanded = true;
                }
            }
        }
        IslandLayer {
            id: mini
            x: Math.round((shell.bodyWidth - width) / 2)
            active: root.compact
            ms: root.ms
            inset: root.u(7)
            atBottom: root.bottom
            width: Math.max(1, root.compactWidth - root.u(18))
            height: strip.implicitHeight
            Compact {
                id: strip
                onIdleClick: doubleClick => root.idleClick(doubleClick)
                splitAgent: rail.showAgent
                outputName: root.outputName
                anchors.fill: parent
                plugin: root.plugin
                m: root.m
                atBottom: root.bottom
                showBars: root.showBars && root.compact
                showTrack: root.showTrack
                ms: root.ms
                onReveal: root.revealed = true
            }
        }
        IslandLayer {
            id: panel
            active: root.expanded
            ms: root.ms
            inset: root.u(13)
            atBottom: root.bottom
            width: Math.max(1, root.panelWidth - root.u(28))
            height: Math.max(1, Math.min(playerPanel.implicitHeight,
                root.available - root.infoHeight - (root.shelfOpen ? root.u(74) : 0)))
            Flickable {
                id: panelScroll
                // Let hover scaling use part of the existing outer padding.
                readonly property int bleed: root.u(4)
                anchors.fill: parent
                anchors.margins: -bleed
                clip: true
                contentWidth: width
                contentHeight: playerPanel.implicitHeight + 2 * bleed
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick
                interactive: contentHeight > height
                ScrollBar.vertical: ScrollBar { policy: panelScroll.interactive ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff }
                PlayerPanel {
                    id: playerPanel
                    onEnabledChanged: if (enabled && root.shortcutFocus) Qt.callLater(focusInput)
                    onPageMoved: {
                        panelScroll.cancelFlick();
                        panelScroll.contentY = 0;
                    }
                    panelExpanded: root.expanded
                    x: panelScroll.bleed
                    y: panelScroll.bleed
                    width: Math.max(1, panel.width - (panelScroll.interactive ? root.u(8) : 0))
                    height: implicitHeight
                    plugin: root.plugin
                    m: root.m
                    configuring: root.configuring
                    available: root.available
                    atBottom: root.bottom
                    showBars: root.showBars && root.expanded
                    showTrack: root.showTrack
                    ms: root.ms
                    onReveal: root.revealed = true
                }
            }
        }
        IslandLayer {
            id: statusLine
            active: root.brief
            ms: root.ms
            inset: root.padY + root.primaryHeight + (root.solo ? 0 : root.u(8))
            width: Math.max(1, root.targetWidth - root.u(34))
            height: root.u(28)
            atBottom: root.bottom
            Brief {
                anchors.fill: parent
                m: root.m
                plugin: root.plugin
                ms: root.ms
            }
            MouseArea {
                anchors.fill: parent
                enabled: root.m.hud.kind === "notice" && root.m.preview && !!root.m.notification
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.m.notice = "";
                    root.m.panelOutput = root.outputName;
                    root.m.showPage("notice");
                }
            }
        }
        IslandLayer {
            id: shelfArea
            active: root.shelfOpen
            ms: root.ms
            inset: root.padY + root.primaryHeight + root.infoHeight + root.u(8)
            width: Math.max(1, root.expanded ? panel.width : root.compactWidth - root.u(20))
            height: shelf.implicitHeight
            atBottom: root.bottom
            FileShelf {
                id: shelf
                anchors.fill: parent
                plugin: root.plugin
                m: root.m
                receiving: root.incoming
                rowLimit: Math.min(m.option("maxRows"), Math.max(1, Math.floor(
                    (root.available - root.primaryHeight - root.infoHeight - root.u(70)) / root.u(44))))
            }
        }

        DropArea {
            id: dropZone
            anchors.fill: parent
            enabled: root.m.shelfEnabled && !root.configuring && !root.m.dragging
            onEntered: drag => {
                drag.accepted = (drag.hasUrls || drag.hasText || drag.formats.includes("text/uri-list"))
                    && !!(drag.supportedActions & Qt.CopyAction);
                if (drag.accepted) drag.accept(Qt.CopyAction);
            }
            onDropped: drop => {
                if (root.m.dragging || !(drop.supportedActions & Qt.CopyAction)) {
                    drop.accepted = false;
                    return;
                }
                if (!root.m.addFiles(drop.urls || [])) {
                    const link = (drop.urls || []).map(url => String(url)).filter(url => /^https?:\/\//i.test(url)).join("\n");
                    const text = link || (!drop.hasUrls && drop.hasText ? drop.text : "");
                    if (text.trim() && text.length <= 32000) {
                        root.m.panelOutput = root.outputName;
                        if (root.m.bridge.accept(text)) {
                            drop.accept(Qt.CopyAction);
                            root.revealed = false;
                            return;
                        }
                    }
                    drop.accepted = false;
                    return;
                }
                drop.accept(Qt.CopyAction);
                root.revealed = true;
                linger.restart();
            }
        }
    }
}
