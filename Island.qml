pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "IslandMetrics.js" as Metrics
import "Options.js" as Options
import "Studio.js" as Design
import Quickshell
import qs.sdk
import qs.reusables
import qs as Shell

IslandWindow {
    id: root
    readonly property var m: plugin.main
    readonly property string outputName: screen ? screen.name : ""
    readonly property var d: m.designFor(outputName)
    readonly property bool customized: d.designed
    function activatePart(key) {
        if (key==="files") { revealed=true; return; }
        const target=({timer:"timer",charge:"timer",agent:"chat",date:"calendar",clock:"calendar",music:"open",visualizer:"playPause"})[key];
        m.perform(target||"settings",outputName);
    }
    DetachedPod { island: root; group:"leftPod" }
    DetachedPod { island: root; group:"rightPod" }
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
    readonly property bool solo: !customized && brief && !expanded && !showTrack && !shelfOpen && !m.hasFiles && !m.aiVisible
    readonly property bool activityOnly: !customized && !expanded && !showTrack && m.aiVisible
    readonly property bool small: !customized && !expanded && !showTrack && !brief && !shelfOpen && !activityOnly
    readonly property bool clockEnabled: !!m.option("idleClock") && !!m.option("idleHandle")
    readonly property bool compact: !expanded && !small && !solo && !activityOnly
    readonly property string placement: d.anchor==="follow" ? m.option("placement") : d.anchor
    readonly property bool free: placement==="free"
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
    readonly property int panelWidth: Math.min(maxWidth, u(configuring ? 460 : d.customSize ? d.panelWidth : toolsOpen ? Math.max(448, m.option("islandWidth")) : Math.max(396, m.option("islandWidth"))))
    readonly property int compactWidth: Math.min(maxWidth, u(Math.max(shelfOpen?324:0, d.customSize||customized ? d.compactWidth : m.option("islandWidth"))))
    readonly property int padY: u(expanded ? 13 : compact || activityOnly ? 7 : 6)
    readonly property int primaryHeight: expanded ? panel.height : small ? handle.height : activityOnly ? aiLine.height : compact ? mini.height : 0
    readonly property int infoHeight: brief ? statusLine.height + (solo ? 0 : u(8)) : 0
    readonly property bool split: !customized && m.option("splitActivities") && !expanded && !brief && !shelfOpen
    readonly property int railRoom: maxWidth - mainWidth
    readonly property int targetWidth: Math.min(maxWidth, mainWidth + (rail.implicitWidth ? rail.implicitWidth + u(6) : 0))
    readonly property int mainWidth: expanded ? panelWidth : small ? Metrics.boundedWidth(u(m.hasFiles ? 134 : 112), maxWidth)
        : activityOnly && !shelfOpen ? Math.min(maxWidth, u(m.hasFiles ? 302 : 256))
        : solo ? Math.min(maxWidth, u(m.volumeVisible || m.hud.kind === "lock" ? 228 : 332)) : compactWidth
    readonly property int targetHeight: Math.max(1, Math.min(metrics.height, Math.ceil(2 * padY + primaryHeight + infoHeight
        + (shelfOpen ? u(8) + shelf.implicitHeight : 0))))
    readonly property int ms: mounted && !m.sessionLocked ? (d.customMotion ? d.speed : Options.motionMs(plugin)) : 0
    readonly property bool animated: ms > 0
    property bool mounted: false
    property bool revealed: false
    onShelfOpenChanged: {
        if (shelfOpen) m.shelfOwner = root;
        else if (m && m.shelfOwner === root) m.shelfOwner = null;
    }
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

    // Expand the input region only while there is something to fold. Keep
    // the desktop reachable during native drag-and-drop and Studio edits.
    readonly property bool catchOutside: !m.sessionLocked && !m.dragging && !incoming
        && (m.expanded || !!m.shelfOwner) && !plugin.windows.isOpen("studio")
    layer: expanded ? "overlay" : "top"
    readonly property bool coverOutput: catchOutside && (expanded || !Shell.Compositor.isFullscreenOn(screen))
    // Reanchoring sends a synthetic leave/enter pair on some compositors.
    // Only defer a short linger during that configure, never an outside click.
    onCoverOutputChanged: if (coverOutput) settling.restart()
    Timer { id: settling; interval: 160 }
    readonly property bool shortcutOpen: m.expanded && !m.sessionLocked && !m.preferencesOpen
        && !!m.keyboardRequest && (m.page === "chat" || m.page === "notes")
    shortcutFocus: expanded && shortcutOpen
    dismissOnOtherScreen: catchOutside && !coverOutput
    onOutsidePressed: m.foldOutside()
    exclusiveZone: 0
    keyboardFocus: expanded
    anchors {
        top: root.coverOutput || !root.bottom
        bottom: root.coverOutput || root.bottom
        left: root.coverOutput || root.left || root.free
        right: root.coverOutput || root.right
    }
    margins {
        top: root.coverOutput || root.bottom ? 0 : root.free ? Math.min(root.d.offsetY,Math.max(0,root.screenH-root.targetHeight)) : root.gap
        bottom: !root.coverOutput && root.bottom ? root.gap : 0
        left: root.free && !root.coverOutput ? Math.min(root.d.offsetX,Math.max(0,root.screenW-root.targetWidth)) : !root.coverOutput && root.left ? root.gap : 0
        right: !root.coverOutput && root.right ? root.gap : 0
    }

    // Resizing a centered layer surface moves its origin a frame before Qt
    // receives the new geometry on some compositors. Reserve the usual panel
    // footprint once. The idle input mask only covers the visible capsule.
    readonly property int panelFootprint: Math.max(panelWidth,u(460))
    property real reserveHeight: 0
    property size frameSize: Qt.size(0, 0)
    readonly property int corner: d.customCorners ? u(d.radius) : m.option("shape") === "theme" ? plugin.theme.borderRadius
        : m.option("shape") === "soft" ? u(12) : u(shelfOpen || expanded || (brief && !solo) ? 25 : 32)
    property real frameCorner: 0
    implicitWidth: animated && !free ? Math.min(maxWidth, Math.max(panelFootprint, targetWidth)) : targetWidth
    implicitHeight: animated && !free ? Math.min(metrics.height, Math.max(u(500), reserveHeight)) : targetHeight
    // Popup menus live above this background, so their entries remain clickable.
    Region { id: capsule; item: shell; radius: shell.radius }
    mask: coverOutput ? null : capsule
    MouseArea {
        anchors.fill: parent
        enabled: root.coverOutput
        acceptedButtons: Qt.LeftButton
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
            easing.bezierCurve: Design.timing(root.d)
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
    function runGesture(action, fallback) {
        const key=action==="default"?fallback:action;
        if(key==="shelf") { revealed=!revealed;return; }
        m.perform(key,outputName);
    }
    function idleClick(doubleClick) {
        if (expanded || m.sessionLocked) return;
        if (!m.option("gestures")) {runGesture("open","open");return;}
        if (showTrack && d.doubleClick==="default") { if(!doubleClick) runGesture(d.click,"open");return; }
        if (doubleClick || clockClick.running) {
            clockClick.stop();
            runGesture(d.doubleClick,"calendar");
        } else clockClick.start();
    }
    Timer {
        id: clockClick
        interval: Qt.styleHints.mouseDoubleClickInterval
        onTriggered: if (!root.m.expanded && !root.m.sessionLocked) root.runGesture(root.d.click,"open")
    }
    Timer {
        id: reveal
        interval: root.m.option("revealMs")
        onTriggered: if (!moveIsland.active && !clockClick.running && !press.active && hover.hovered && hover.point.position.x < shell.bodyWidth && !root.configuring && !root.toolsOpen && root.m.shelfEnabled) root.revealed = true
    }
    Timer {
        id: linger
        interval: Math.max(root.m.option("lingerMs"), settling.running ? settling.interval : 0)
        onTriggered: if (!hover.hovered && !root.incoming && !root.m.dragging) root.revealed = false
    }
    Connections {
        target: root.m
        function onOutsideClicked() {
            clockClick.stop();
            reveal.stop();
            linger.stop();
            root.revealed = false;
        }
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
        readonly property int edgeGap: root.coverOutput ? root.gap : 0
        x: root.free ? (root.coverOutput ? Math.min(root.d.offsetX,parent.width-width) : 0) : root.left ? edgeGap : root.right ? parent.width - width - edgeGap : Math.round((parent.width - width) / 2)
        y: root.free ? (root.coverOutput ? Math.min(root.d.offsetY,parent.height-height) : 0) : root.bottom ? Math.round(parent.height - height) - edgeGap : edgeGap
        radius: Math.min(width / 2, height / 2, root.animated ? root.frameCorner : root.corner)
        color: "transparent"
        property real extra: rail.implicitWidth > 0 ? rail.implicitWidth + root.u(6) : 0
        Behavior on extra { NumberAnimation { duration: root.ms; easing.type: Easing.OutCubic } }
        readonly property int bodyWidth: Math.max(1, width - extra)
        CapsuleSurface {
            width: shell.bodyWidth
            height: shell.height
            radius: shell.radius
            scale: !root.expanded && press.active && !moveIsland.active && shell.inHeader(press.point.pressPosition) ? 0.985 : 1
            Behavior on scale {
                enabled: root.ms > 0
                NumberAnimation { duration: Math.min(150, root.ms); easing.type: Easing.OutQuint }
            }
            design: root.configuring ? {opacity:100, frost:0} : root.d
            fill: root.configuring ? root.plugin.theme.base : root.d.bg || root.plugin.theme[root.m.option("background")]
        }
        TapHandler {
            enabled: !root.expanded && root.m.option("gestures")
            acceptedButtons: Qt.RightButton | Qt.MiddleButton
            onTapped: (point,button)=>root.runGesture(button===Qt.MiddleButton?root.d.middleClick:root.d.rightClick,
                button===Qt.MiddleButton?"playPause":"settings")
        }
        // Observe the same pointer stream as the controls. A raised sibling
        // with its own DragHandler consumes presses before MouseArea sees them.
        function inHeader(point) {
            if (point.x >= bodyWidth) return false;
            const y = root.bottom ? height - point.y : point.y;
            return y >= 0 && y < root.primaryHeight + root.padY * 2;
        }
        // Fill the gaps around the title and clock, behind all actual buttons.
        MouseArea {
            enabled: !root.expanded
            width: shell.bodyWidth
            height: Math.min(shell.height, root.primaryHeight + root.padY * 2)
            y: root.bottom ? shell.height - height : 0
            cursorShape: Qt.PointingHandCursor
            onClicked: root.idleClick(false)
            onDoubleClicked: root.idleClick(true)
        }
        DragHandler {
            id: moveIsland
            enabled: !root.expanded && root.d.moveEnabled && !root.incoming && !root.m.dragging
                && (!press.active || shell.inHeader(press.point.pressPosition))
            acceptedButtons: Qt.LeftButton
            target: null
            property vector2d lastDrop: Qt.vector2d(0, 0)
            dragThreshold: root.u(9)
            property point origin
            onActiveChanged: {
                if (active) {
                    clockClick.stop();
                    reveal.stop();
                    origin=Qt.point(root.free ? (root.coverOutput ? shell.x : root.margins.left) : root.left ? root.gap : root.right ?
                        root.screenW-root.gap-shell.width : (root.screenW-shell.width)/2,
                        root.free ? (root.coverOutput ? shell.y : root.margins.top) : root.bottom ? root.screenH-shell.height-root.gap : root.gap);
                } else if(enabled) {
                    root.m.place(root.outputName,"center",Math.min(root.screenW-shell.width,origin.x+(persistentTranslation.x - lastDrop.x)),
                        Math.min(root.screenH-shell.height,origin.y+(persistentTranslation.y - lastDrop.y)));
                    lastDrop = persistentTranslation;
                }
            }
        }
        WheelStepper {
            id: volumeSteps
            onStepped: delta => {
                if (!root.m.audioAllowed || !root.plugin.audio) return;
                const audio = root.plugin.audio;
                const limit = Math.max(1, audio.volume);
                audio.setVolume(Math.max(0, Math.min(limit, audio.volume + delta * 0.05)));
            }
        }
        WheelStepper {
            id: trackSteps
            onStepped: delta => {
                if (trackDelay.running) return;
                if (delta < 0) root.m.nextTrack();
                else root.m.previousTrack();
                trackDelay.restart();
            }
        }
        WheelHandler {
            enabled: !root.expanded && root.m.option("gestures") && (root.showTrack || root.d.wheel!=="volume" || root.d.sideways!=="tracks")
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            orientation: Qt.Vertical | Qt.Horizontal
            onWheel: event => {
                // The folded layer has no keyboard focus. Use the dominant axis
                // so that a diagonal swipe never adjusts both music and volume.
                const delta = event.angleDelta;
                const side=Math.abs(delta.x)>Math.abs(delta.y);
                const value=side?delta.x:delta.y;
                const action=side?root.d.sideways:root.d.wheel;
                if (action==="tracks") { volumeSteps.reset(); trackSteps.feed(value); }
                else if (action==="volume") { trackSteps.reset(); volumeSteps.feed(value); }
            }
        }
        Timer { id: trackDelay; interval: 300 }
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
            if (root.configuring && playerPanel.menuOpen) {
                playerPanel.settingsView.activeDropdown.hidePopup();
                playerPanel.settingsView.activeDropdown.stopEditing();
                return;
            }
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
                    root.m.showSettings(false);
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
            height: root.customized || root.d.customSize ? root.u(root.d.compactHeight-14) : strip.implicitHeight
            StudioStrip {
                anchors.fill: parent
                visible: root.customized
                d: root.d
                group: "center"
                m: root.m
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.idleClick(false)
                    onDoubleClicked: root.idleClick(true)
                }
            }
            Compact {
                id: strip
                visible: !root.customized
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
            height: Math.max(1, Math.min(!root.configuring && root.d.customSize ? root.u(root.d.panelHeight-26) : playerPanel.implicitHeight,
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
