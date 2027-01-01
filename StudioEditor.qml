pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import qs as Shell
import qs.sdk
import "Studio.js" as Design

Item {
    id: editor
    required property var plugin
    property var screen: Quickshell.screens[0]
    property bool inlineMode: false
    signal closed()
    readonly property bool tiny: width < u(530)
    readonly property var m: plugin.main
    readonly property var theme: plugin.theme
    readonly property int sh: screen ? screen.height : 800
    readonly property bool narrow: width < u(820)
    readonly property var screenNames: Quickshell.screens.map(s => s.name)
    // Keep the destination explicit if an output disappears mid-edit.
    readonly property var outputNames: [""].concat(screenNames, output && !screenNames.includes(output) ? [output] : [])
    readonly property var sections: Design.sections.filter(s=>!m.aiOff || s!=="clients")
    onSectionsChanged: if (section==="clients" && m.aiOff) section="arrange"
    readonly property int ms: Math.min(280, draft.customMotion ? draft.speed : m.motionMs)
    readonly property bool instant: section === "clients" || section === "shortcuts"
    property string confirmingReset: ""
    property bool ready: false
    signal localReset(string scope)
    function resetPage() {
        if (section === "clients" && m.ai.busy) return;
        if (confirmingReset !== section) {
            confirmingReset = section;
            discard = false;
            return;
        }
        confirmingReset = "";
        if (instant) {
            // End any editing before clearing the local fields, so a later
            // focus-out cannot restore a folder from an old draft.
            surface.forceActiveFocus();
            Design.resetLocal(plugin, section);
            localReset(section);
        } else {
            surface.forceActiveFocus();
            updateDraft(Design.resetLayout(draft, section));
        }
        tell(t(!instant && dirty ? "resetPending" : "resetDone"));
        slide.enter(-1);
    }
    property string section: "arrange"
    property string output: ""
    property var draft: Design.clean({})
    property var savedDesign: Design.clean({})
    property var undoStack: []
    property string message: ""
    property bool expandedPreview: false
    onSectionChanged: {
        expandedPreview = section === "tabs";
        confirmingReset = "";
        message = "";
    }
    property bool discard: false
    readonly property bool dirty: JSON.stringify(draft) !== JSON.stringify(savedDesign)
    readonly property color accent: theme[m.option("accent")]
    function u(n) {
        return Math.round(plugin.s(n));
    }
    function t(k) {
        return m.tr(k);
    }
    function tell(s) {
        message = s;
        feedback.restart();
    }
    function loadOutput(name) {
        output = name;
        confirmingReset = "";
        savedDesign = m.designFor(name);
        draft = savedDesign;
        undoStack = [];
        discard = false;
    }
    function updateDraft(data) {
        confirmingReset = "";
        const next = Design.clean(data);
        if (JSON.stringify(next) === JSON.stringify(draft))
            return;
        undoStack = undoStack.slice(-39).concat([draft]);
        draft = next;
        discard = false;
    }
    function change(key, value) {
        const next = Object.assign({}, draft);
        next[key] = value;
        if (["compactWidth", "compactHeight", "panelWidth", "panelHeight"].includes(key))
            next.customSize = true;
        if (["speed", "smoothness", "bounce"].includes(key))
            next.customMotion = true;
        if (key === "radius")
            next.customCorners = true;
        if (["parts", "spacing", "compactWidth", "compactHeight", "fontSize", "iconSize"].includes(key))
            next.designed = true;
        updateDraft(next);
    }
    function editRow(list, index, key, value) {
        const rows = draft[list].slice();
        const item = Object.assign({}, rows[index]);
        item[key] = value;
        rows[index] = item;
        change(list, rows);
    }
    function move(list, a, b) {
        if (a!==b && b>=0 && b<draft[list].length) change(list, Design.move(draft[list], a, b));
    }
    function apply() {
        confirmingReset = "";
        m.saveDesign(output, draft);
        savedDesign = draft;
        discard = false;
        tell(t("applied"));
    }
    function exitWindow() {
        if (confirmingReset) { confirmingReset = ""; return; }
        if (dirty && !discard) {
            discard = true;
            return;
        }
        closed();
    }
    Timer {
        id: feedback
        interval: 3200
        onTriggered: editor.message = ""
    }
    Component.onCompleted: {
        section = inlineMode || (m.aiOff && m.studioStart==="clients") ? "arrange" : m.studioStart;
        const current=plugin.shell?.focusedScreen || Shell.Compositor.focusedScreen() || screen;
        const name=current ? current.name : "";
        // A default legacy snapshot should open the shared layout. A display
        // with its own edits should open exactly what the user sees there.
        loadOutput(name && Design.screenPatch(m.layoutData,m.designFor(name)) ? name : "");
        Qt.callLater(() => { if (editor) editor.ready = true; });
    }
    Shortcut {
        enabled: !editor.inlineMode
        sequence: "Escape"
        onActivated: editor.exitWindow()
    }
    Rectangle {
        id: surface
        anchors.fill: parent
        color: editor.theme.base
        radius: editor.u(22)
        opacity: editor.ready ? 1 : 0
        scale: editor.ready ? 1 : 0.978
        Behavior on opacity { NumberAnimation { duration: Math.min(170, editor.ms); easing.type: Easing.OutQuad } }
        Behavior on scale { NumberAnimation { duration: editor.ms; easing.type: Easing.OutQuint } }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: editor.u(editor.inlineMode ? 4 : 17)
            spacing: editor.u(editor.inlineMode ? 7 : 13)
            RowLayout {
                Layout.fillWidth: true
                spacing: editor.u(9)
                PluginIcon {
                    text: "󰎆"
                    color: editor.accent
                    font.pixelSize: editor.u(25)
                }
                PluginText {
                    Layout.fillWidth: true
                    text: editor.t("studio")
                    Layout.minimumWidth: 0
                    font.pixelSize: editor.u(18)
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }
                PluginDropdown {
                    id: outputs
                    visible: !editor.narrow || !!editor.output
                    readonly property var names: editor.outputNames
                    options: [editor.t("allScreens")].concat(names.slice(1))
                    currentIndex: Math.max(0, names.indexOf(editor.output))
                    implicitWidth: editor.u(editor.narrow ? 112 : 172)
                    enabled: !editor.dirty
                    onValueChanged: index => editor.loadOutput(names[index])
                }
                IconAction {
                    plugin: editor.plugin
                    label: editor.t("undo")
                    icon: "󰕌"
                    enabled: editor.undoStack.length > 0 && !editor.confirmingReset
                    onClicked: {
                        editor.draft = editor.undoStack[editor.undoStack.length - 1];
                        editor.undoStack = editor.undoStack.slice(0, -1);
                    }
                }
                PluginButton {
                    text: editor.t("applyDesign")
                    icon: "󰄬"
                    enabled: editor.dirty
                    accentColor: enabled ? editor.accent : editor.theme.surface0
                    textColor: enabled ? editor.theme.crust : editor.theme.subtext0
                    onClicked: editor.apply()
                }
                IconAction {
                    plugin: editor.plugin
                    label: editor.t("accessCancel")
                    icon: "󰅖"
                    onClicked: editor.exitWindow()
                }
            }
            GridLayout {
                Layout.fillWidth: true
                columns: editor.narrow ? 4 : 8
                columnSpacing: editor.u(5)
                rowSpacing: columnSpacing
                Repeater {
                    model: editor.sections
                    delegate: StudioTab {
                        id: category
                        required property string modelData
                        selected: editor.section === modelData
                        theme: editor.theme
                        highlight: editor.accent
                        duration: editor.ms
                        readonly property var labels: ({
                                paint: "styleTab",
                                display: "positionTab",
                                behavior: "gestureTab",
                                shortcuts: "launchTab",
                                clients: "accessTab"
                            })
                        horizontalPadding: editor.u(4)
                        text: editor.t(labels[modelData] || modelData)
                        Accessible.name: editor.t(modelData)
                        onClicked: {
                            editor.section = modelData;
                            view.contentY = 0;
                            editor.discard = false;
                        }
                    }
                }
            }
            ColumnLayout {
                spacing: editor.u(10)
                Layout.fillWidth: true
                Layout.fillHeight: true
                Item {
                    id: previewSlot
                    Layout.fillWidth: true
                    readonly property int fullHeight: editor.u(editor.tiny || editor.height < editor.u(635) ? 124 : 152)
                    property real amount: editor.instant ? 0 : 1
                    Layout.preferredHeight: fullHeight * amount
                    Layout.minimumHeight: 0
                    clip: true
                    opacity: amount
                    Behavior on amount {
                        enabled: editor.ready && editor.ms > 0
                        NumberAnimation { duration: editor.ms; easing.type: Easing.OutCubic }
                    }
                    StudioPreview {
                        width: parent.width
                        height: previewSlot.fullHeight
                        visible: previewSlot.amount > 0 && editor.visible
                        studio: editor
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: editor.u(9)
                    PluginText {
                        Layout.fillWidth: true
                        text: editor.confirmingReset ? editor.t(editor.section === "clients" ? "confirmClients" : editor.section === "shortcuts" ? "confirmLaunchers" : "resetConfirm") : editor.t(editor.section)
                        font.weight: Font.Bold
                        font.pixelSize: editor.u(editor.confirmingReset ? 12 : 16)
                        elide: Text.ElideRight
                        wrapMode: editor.confirmingReset ? Text.Wrap : Text.NoWrap
                        maximumLineCount: 2
                        opacity: slide.alpha
                    }
                    PluginText {
                        visible: !editor.narrow && !editor.confirmingReset
                        text: editor.message || editor.t(editor.instant ? "instant" : editor.dirty ? "pending" : "livePreview")
                        color: editor.message ? editor.accent : editor.theme.subtext0
                        font.pixelSize: editor.u(11)
                        Behavior on color { ColorAnimation { duration: Math.min(editor.ms,150) } }
                    }
                    PluginButton {
                        visible: !!editor.confirmingReset
                        text: editor.t("accessCancel")
                        onClicked: editor.confirmingReset = ""
                    }
                    PluginButton {
                        objectName: "resetStudioPage"
                        icon: "󰑐"
                        text: editor.t(editor.confirmingReset ? "resetTimer" : editor.section === "profiles" ? "resetLayout" : "resetPage")
                        enabled: editor.section !== "clients" || !editor.m.ai.busy
                        horizontalPadding: editor.u(10)
                        accentColor: editor.confirmingReset ? editor.theme.red : editor.theme.surface0
                        textColor: editor.confirmingReset ? editor.theme.crust : editor.theme.text
                        onClicked: editor.resetPage()
                    }
                }
                Flickable {
                    id: view
                    enabled: !editor.confirmingReset
                    opacity: enabled ? 1 : 0.54
                    Behavior on opacity { NumberAnimation { duration: Math.min(150, editor.ms); easing.type: Easing.OutQuad } }
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: body.implicitHeight + editor.u(12)
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                    }
                    Loader {
                        id: body
                        width: view.width - editor.u(12)
                        sourceComponent: switch (editor.section) {
                        case "tabs":
                        case "arrange":
                            return lists;
                        case "shortcuts":
                        case "clients":
                        case "profiles":
                            return tools;
                        default:
                            return fields;
                        }
                        transform: PageSlide {
                            id: slide
                            position: editor.sections.indexOf(editor.section)
                            distance: editor.u(32)
                            ms: editor.ms
                        }
                        opacity: slide.alpha
                    }
                    Component {
                        id: lists
                        StudioList {
                            studio: editor
                        }
                    }
                    Component {
                        id: tools
                        StudioTools {
                            studio: editor
                        }
                    }
                    Component {
                        id: fields
                        StudioFields {
                            studio: editor
                        }
                    }
                }
                RowLayout {
                    visible: editor.discard
                    PluginText {
                        Layout.fillWidth: true
                        text: editor.t("discardHint")
                        wrapMode: Text.Wrap
                    }
                    PluginButton {
                        text: editor.t("accessCancel")
                        onClicked: editor.discard = false
                    }
                    PluginButton {
                        text: editor.t("discard")
                        accentColor: editor.theme.red
                        textColor: editor.theme.crust
                        onClicked: editor.exitWindow()
                    }
                }
            }
        }
    }
}
