pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import qs as Shell
import qs.sdk
import "Studio.js" as Design

PluginWindow {
    id: editor
    readonly property var m: plugin.main
    readonly property var theme: plugin.theme
    readonly property int sw: screen ? screen.width : 1280
    readonly property int sh: screen ? screen.height : 800
    readonly property bool narrow: width < u(820)
    readonly property var screenNames: Quickshell.screens.map(s => s.name)
    readonly property var sections: ["arrange", "tabs", "paint", "display", "behavior", "profiles", "shortcuts", "clients"]
    property string section: "arrange"
    property string output: ""
    property var draft: Design.clean({})
    property var baseline: Design.clean({})
    property var undoStack: []
    property string message: ""
    property bool expandedPreview: false
    onSectionChanged: expandedPreview = section === "tabs"
    property bool discard: false
    readonly property bool dirty: JSON.stringify(draft) !== JSON.stringify(baseline)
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
        baseline = m.designFor(name);
        draft = baseline;
        undoStack = [];
        discard = false;
    }
    function update(data) {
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
        if (key === "offsetX" || key === "offsetY")
            next.anchor = "free";
        update(next);
    }
    function editRow(list, index, key, value) {
        const rows = draft[list].slice();
        const item = Object.assign({}, rows[index]);
        item[key] = value;
        rows[index] = item;
        change(list, rows);
    }
    function move(list, a, b) {
        change(list, Design.move(draft[list], a, b));
    }
    function apply() {
        m.saveDesign(output, draft);
        baseline = draft;
        discard = false;
        tell(t("applied"));
    }
    function exitWindow() {
        if (dirty && !discard) {
            discard = true;
            return;
        }
        plugin.windows.close("studio");
    }
    Timer {
        id: feedback
        interval: 3200
        onTriggered: editor.message = ""
    }
    layer: "overlay"
    keyboardFocus: true
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: Math.min(sw - u(24), u(896))
    implicitHeight: Math.min(sh - u(36), u(746))
    mask: Region {
        item: surface
        radius: surface.radius
    }
    Component.onCompleted: {
        const target = Shell.Compositor.focusedScreen();
        if (target)
            screen = target;
        section = m.studioStart;
        loadOutput("");
    }
    Shortcut {
        sequence: "Escape"
        onActivated: editor.exitWindow()
    }
    Rectangle {
        id: surface
        anchors.fill: parent
        color: editor.theme.base
        radius: editor.u(22)
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: editor.u(17)
            spacing: editor.u(13)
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
                    font.pixelSize: editor.u(18)
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }
                PluginDropdown {
                    id: outputs
                    visible: !editor.narrow
                    readonly property var names: [""].concat(Quickshell.screens.map(s => s.name))
                    options: [editor.t("allScreens")].concat(names.slice(1))
                    currentIndex: Math.max(0, names.indexOf(editor.output))
                    implicitWidth: editor.u(172)
                    enabled: !editor.dirty
                    onValueChanged: index => editor.loadOutput(names[index])
                }
                IconAction {
                    plugin: editor.plugin
                    label: editor.t("undo")
                    icon: "󰕌"
                    enabled: editor.undoStack.length > 0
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
                    delegate: PluginButton {
                        id: category
                        required property string modelData
                        readonly property bool selected: editor.section === modelData
                        readonly property var labels: ({
                                paint: "styleTab",
                                display: "positionTab",
                                behavior: "gestureTab",
                                shortcuts: "launchTab",
                                clients: "accessTab"
                            })
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.minimumWidth: 0
                        horizontalPadding: editor.u(4)
                        text: editor.t(labels[modelData] || modelData)
                        textColor: selected ? editor.theme.crust : editor.theme.text
                        accentColor: selected ? editor.accent : editor.theme.surface0
                        Accessible.name: editor.t(modelData)
                        Accessible.role: Accessible.PageTab
                        Accessible.selected: selected
                        Accessible.onPressAction: clicked()
                        Keys.onReturnPressed: clicked()
                        Keys.onSpacePressed: clicked()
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
                StudioPreview {
                    Layout.fillWidth: true
                    Layout.preferredHeight: editor.u(editor.sh < editor.u(635) ? 124 : 152)
                    studio: editor
                    visible: !["clients", "shortcuts"].includes(editor.section)
                }
                RowLayout {
                    Layout.fillWidth: true
                    PluginText {
                        Layout.fillWidth: true
                        text: editor.t(editor.section)
                        font.weight: Font.Bold
                        font.pixelSize: editor.u(16)
                        elide: Text.ElideRight
                    }
                    PluginText {
                        visible: !editor.narrow
                        text: editor.message || editor.t(["clients", "shortcuts"].includes(editor.section) ? "instant" : editor.dirty ? "pending" : "livePreview")
                        color: editor.message ? editor.accent : editor.theme.subtext0
                        font.pixelSize: editor.u(11)
                    }
                }
                Flickable {
                    id: view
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
                            distance: editor.u(26)
                            ms: editor.m.motionMs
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
