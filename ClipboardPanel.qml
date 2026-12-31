pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.sdk
import "Clip.js" as Clip

ColumnLayout {
    id: panel
    objectName: "islandClipboard"
    required property var m
    required property int limit
    required property var outputScreen
    required property int revision
    required property string cacheDir
    readonly property var api: m.plugin
    readonly property var theme: api.theme
    readonly property bool activePage: m.ready && m.clipboardEnabled && !m.hidden && m.expanded &&
        m.page==="clipboard" && !m.preferencesOpen && !m.sessionLocked && !api.shell?.locked
    readonly property bool listening: feed.permitted
    readonly property bool holdOpen: !!feed.confirmation || feed.changing || (search.hasFocus && !!search.text)
    readonly property bool unavailable: !feed.permitted || feed.failed
    readonly property string currentId: String(feed.rows[list.currentIndex]?.id || "")
    spacing: u(8)
    function u(n) { return Math.round(api.s(n)); }
    function focusInput() {
        if (activePage && listening && search.enabled) search.forceInputFocus();
    }
    function openNative() {
        if (!activePage || !api.shell || !api.shell.open) return;
        if (api.shell.open("clipboard","",outputScreen)) m.expanded=false;
    }
    function move(delta) {
        if (!feed.rows.length) return;
        const n=Math.max(0,Math.min(feed.rows.length-1,list.currentIndex+delta));
        list.currentIndex=n;
        list.positionViewAtIndex(n,ListView.Contain);
        if (delta>0 && n===feed.rows.length-1 && feed.more) feed.next();
    }
    function navigate(event) {
        if (event.key===Qt.Key_Down || event.key===Qt.Key_Up)
            move(event.key===Qt.Key_Down ? 1 : -1);
        else if (event.key===Qt.Key_P && (event.modifiers & Qt.ControlModifier)) {
            if (!event.isAutoRepeat) feed.act("pin",currentId);
        } else if (event.key===Qt.Key_Escape && feed.confirmation) feed.confirmation="";
        else if (event.key===Qt.Key_Escape && search.text) search.clear();
        else return;
        event.accepted=true;
    }
    Keys.onPressed: event=>navigate(event)
    onListeningChanged: if (!listening && search) search.clear()

    ClipboardFeed {
        id: feed
        objectName: "clipboardFeed"
        api: panel.api
        active: panel.activePage
        revision: panel.revision
        cacheDir: panel.cacheDir
        query: search.text
        imageLabel: panel.m.tr("clipImage")
        onCopied: if (panel.activePage) panel.m.expanded=false
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: panel.u(6)
        PluginInput {
            id: search
            objectName: "clipboardSearch"
            plugin: panel.api
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            enabled: feed.permitted && !feed.failed
            placeholderText: panel.m.tr("searchAI")
            Accessible.name: placeholderText
            activeFocusOnTab: true
            maximumLength: 128
            baseColor: panel.m.buttonColor
            accentColor: panel.m.accent
            textColor: panel.m.foreground
            borderColor: "transparent"
            onTextChanged: if (list) list.currentIndex=0
            onAccepted: feed.act("copy",panel.currentId)
        }
        IconAction {
            plugin: panel.api
            label: panel.m.tr("refresh")
            icon: "󰑐"
            enabled: feed.permitted && !feed.pending && !feed.changing
            opacity: enabled ? 1 : 0.5
            onClicked: feed.reset()
        }
        IconAction {
            objectName: "clipboardNative"
            plugin: panel.api
            label: panel.m.tr("clipOpen")
            icon: "󰏌"
            enabled: !!panel.api.shell && panel.activePage
            onClicked: panel.openNative()
        }
    }
    PluginText {
        Layout.fillWidth: true
        visible: !list.count || panel.unavailable || !feed.actions || feed.actionError
        color: feed.actionError ? panel.theme.red : panel.m.secondary
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        font.pixelSize: panel.u(12)
        text: panel.m.tr(panel.unavailable || !feed.actions ? "clipUnavailable" :
            feed.actionError ? "clipError" : feed.pending ? "checking" :
            search.text.trim() ? "noMatches" : "clipEmpty")
    }
    PluginButton {
        Layout.alignment: Qt.AlignHCenter
        visible: (panel.unavailable || !feed.actions || feed.actionError) && !!panel.api.shell
        text: panel.m.tr("clipOpen")
        maxTextWidth: panel.u(240)
        icon: "󰏌"
        accentColor: panel.m.buttonColor
        textColor: panel.m.foreground
        onClicked: panel.openNative()
    }

    ListView {
        id: list
        objectName: "clipboardList"
        visible: count>0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(Math.max(panel.u(50),panel.limit-panel.u(feed.actions ? 94 : 158)),
            panel.u(270),count*panel.u(54)-spacing)
        model: feed.rows.length
        spacing: panel.u(5)
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        activeFocusOnTab: true
        onCountChanged: if (count && (currentIndex<0 || currentIndex>=count)) currentIndex=0
        Keys.onReturnPressed: event=>{ if (!event.isAutoRepeat) feed.act("copy",panel.currentId); }
        Keys.onEnterPressed: event=>{ if (!event.isAutoRepeat) feed.act("copy",panel.currentId); }
        Keys.onDeletePressed: event=>{ if (!event.isAutoRepeat) feed.act("delete",panel.currentId); }
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        delegate: Rectangle {
            id: card
            required property int index
            readonly property var entry: feed.rows[index] || null
            readonly property string key: String(entry?.id || "")
            readonly property bool image: entry?.type==="image"
            readonly property bool selected: list.currentIndex===index && (list.activeFocus || search.hasFocus)
            readonly property bool confirm: !!key && feed.confirmation==="delete"+key
            readonly property color ink: selected ? panel.theme.crust : panel.m.foreground
            width: list.width-(list.contentHeight>list.height ? panel.u(9) : 0)
            height: panel.u(49)
            radius: panel.theme.borderRadius
            color: selected ? panel.m.accent : hover.hovered ? panel.theme.surface1 : panel.m.buttonColor
            Behavior on color { ColorAnimation { duration: Math.round(panel.m.motionMs*0.55) } }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: panel.u(9)
                anchors.rightMargin: panel.u(6)
                spacing: panel.u(5)
                Item {
                    id: target
                    objectName: "clipRestore"+card.index
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.fillHeight: true
                    Accessible.role: Accessible.Button
                    Accessible.name: panel.m.tr("copyLabel")
                    Accessible.onPressAction: feed.act("copy",card.key)
                    HoverHandler { id: hover; cursorShape: feed.ready ? Qt.PointingHandCursor : Qt.ArrowCursor }
                    TapHandler {
                        enabled: feed.ready
                        acceptedButtons: Qt.LeftButton
                        property string held: ""
                        onPressedChanged: if (pressed) held=card.key
                        onTapped: if (held===card.key) feed.act("copy",held)
                    }
                    RowLayout {
                        anchors.fill: parent
                        spacing: panel.u(9)
                        Item {
                            Layout.preferredWidth: panel.u(card.image?48:22)
                            Layout.preferredHeight: panel.u(36)
                            Image {
                                id: thumb
                                anchors.fill: parent
                                source: card.image && panel.listening ? Clip.thumbnail(card.entry,panel.cacheDir) : ""
                                asynchronous: true
                                cache: false
                                sourceSize: Qt.size(96,72)
                                fillMode: Image.PreserveAspectFit
                            }
                            PluginIcon {
                                visible: thumb.status!==Image.Ready
                                anchors.centerIn: parent
                                color: card.ink
                                font.pixelSize: panel.u(17)
                                text: card.image ? "󰋩" : /^https?:\/\//i.test(card.entry?.content || "") ? "󰌷" : "󰈙"
                            }
                        }
                        PluginText {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            textFormat: Text.PlainText
                            text: card.image ? panel.m.tr("clipImage") : card.entry?.content || ""
                            font.pixelSize: panel.u(12)
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            color: card.ink
                        }
                    }
                }
                IconAction {
                    objectName: "clipPin"+card.index
                    plugin: panel.api
                    size: panel.u(30)
                    enabled: feed.ready
                    visible: feed.actions || !!card.entry?.pinned
                    label: panel.m.tr(card.entry?.pinned ? "unpin" : "pin")
                    icon: card.entry?.pinned ? "󰐃" : "󰤱"
                    accentColor: card.entry?.pinned ? (card.selected ? panel.theme.crust : panel.m.accent) : "transparent"
                    textColor: card.entry?.pinned ? (card.selected ? panel.m.accent : panel.theme.crust) : card.ink
                    onClicked: feed.act("pin",card.key)
                }
                IconAction {
                    objectName: "clipDelete"+card.index
                    plugin: panel.api
                    size: panel.u(30)
                    visible: feed.actions
                    enabled: feed.ready
                    label: panel.m.tr(card.confirm ? "deleteYes" : "delete")
                    icon: card.confirm ? "󰄬" : "󰆴"
                    accentColor: card.confirm ? panel.theme.red : "transparent"
                    textColor: card.confirm ? panel.theme.crust : card.ink
                    onClicked: feed.act("delete",card.key)
                }
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        visible: !search.text.trim() && (feed.more || (feed.actions && list.count>0))
        PluginButton {
            visible: feed.more && !search.text.trim() && feed.confirmation!=="wipe"
            text: panel.m.tr("clipMore")
            enabled: feed.ready || (!feed.actions && !feed.pending)
            accentColor: panel.m.buttonColor
            textColor: panel.m.foreground
            onClicked: feed.next()
        }
        Item { Layout.fillWidth: true }
        PluginButton {
            objectName: "clipWipe"
            visible: feed.actions && list.count>0 && !search.text.trim()
            enabled: feed.ready
            readonly property bool confirming: feed.confirmation==="wipe"
            icon: confirming ? "󰄬" : "󰆴"
            text: panel.m.tr(confirming ? "clipConfirm" : "clipWipe")
            maxTextWidth: panel.u(confirming ? 276 : 140)
            accentColor: confirming ? panel.theme.red : panel.m.buttonColor
            textColor: confirming ? panel.theme.crust : panel.m.foreground
            onClicked: feed.act("wipe","")
        }
    }
}
