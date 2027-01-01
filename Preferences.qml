pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.sdk
import qs.reusables
import "Options.js" as Options

SettingsPage {
    id: prefs
    property int section: 0
    property bool embedded: false
    property bool editingLayout: false
    Loader {
        active: prefs.editingLayout && !!prefs.plugin.main && !prefs.plugin.main.sessionLocked && !prefs.embedded
        visible: active
        Layout.fillWidth: true
        Layout.preferredHeight: prefs.u(648)
        sourceComponent: StudioEditor {
            inlineMode: true
            plugin: prefs.plugin
            onClosed: prefs.editingLayout = false
        }
    }
    // The SDK popup lives in the window overlay, outside the capsule's hover area.
    // Keep the actual control so closing, filtering and unloading all update us.
    property PluginDropdown activeDropdown: null
    readonly property bool menuOpen: !!activeDropdown && activeDropdown.visible
        && (activeDropdown.isOpen || activeDropdown.isEditing)
    property int viewportLimit: u(460)
    readonly property int duration: plugin.main ? plugin.main.motionMs : Options.motionMs(plugin)
    property bool animatePages: false
    readonly property var detector: plugin.main ? plugin.main.ai : null
    Component.onCompleted: Qt.callLater(() => prefs.animatePages = true)
    readonly property color accent: plugin.theme[Options.read(plugin, "accent")]
    spacing: u(10)
    function u(n) { return Math.round(plugin.s(n)); }
    Language { id: strings; plugin: prefs.plugin }
    function tr(key) { return strings.t(key); }
    function choiceLabel(field, key) {
        if (field === "language" && key !== "systemLanguage")
            return Options.languages[key];
        if (field === "provider" && detector) return detector.name(key);
        return tr(key);
    }
    readonly property bool aiOff: Options.read(plugin,"disableAI")
    readonly property var pages: Options.pages.filter(p=>!aiOff || p.key !== "assistants")
    onPagesChanged: if (section >= pages.length) section = Math.max(0,pages.length-1)
    function fieldVisible(field) {
        if (field.key==="downloadNames" && !Options.read(plugin,"liveActivities")) return false;
        return !field.when || Options.read(plugin, field.when);
    }

    PluginButton {
        visible: !prefs.embedded && !prefs.editingLayout
        enabled: !!prefs.plugin.main
        Layout.fillWidth: true
        text: prefs.tr("studio")
        icon: "󰒓"
        accentColor: prefs.accent
        textColor: prefs.plugin.theme.crust
        onClicked: prefs.editingLayout=true
    }
    RowLayout {
        visible: !prefs.editingLayout
        Layout.fillWidth: true
        spacing: prefs.u(5)
        Repeater {
            model: prefs.pages
            StudioTab {
                required property int index
                required property var modelData
                selected: index === prefs.section
                duration: prefs.duration
                highlight: prefs.accent
                theme: prefs.plugin.theme
                horizontalPadding: prefs.u(5)
                text: prefs.tr(modelData.key)
                onClicked: prefs.section = index
            }
        }
    }

    // Only the body scrolls. All sections share the same viewport, so a
    // different row count cannot resize the island or move its navigation.
    Item {
        id: viewport
        visible: !prefs.editingLayout
        Layout.fillWidth: true
        implicitHeight: Math.max(prefs.u(90), Math.min(prefs.u(390), prefs.viewportLimit - prefs.u(44)))
        clip: true
        Repeater {
            model: prefs.pages
            delegate: Loader {
                id: pane
                required property int index
                required property var modelData
                readonly property bool selected: index === prefs.section
                width: viewport.width
                height: viewport.height
                active: selected || opacity > 0
                enabled: selected
                visible: active
                opacity: selected ? 1 : 0
                x: selected ? 0 : (index < prefs.section ? -1 : 1) * prefs.u(46)
                Behavior on x {
                    enabled: prefs.animatePages && prefs.duration > 0
                    NumberAnimation { duration: prefs.duration; easing.type: Easing.OutCubic }
                }
                Behavior on opacity {
                    enabled: prefs.animatePages && prefs.duration > 0
                    NumberAnimation { duration: Math.round(prefs.duration * (pane.selected ? 0.94 : 0.46)); easing.type: Easing.OutQuad }
                }
                sourceComponent: Flickable {
                    id: pageScroll
                    contentWidth: width
                    contentHeight: rows.implicitHeight + prefs.u(8)
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: contentHeight > height
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                    ColumnLayout {
                        id: rows
                        width: pageScroll.width - prefs.u(10)
                        spacing: prefs.spacing
                        y: prefs.u(3)
                        PluginButton {
                            visible: pane.modelData.key === "assistants" && !Options.read(prefs.plugin,"disableAI")
                            Layout.fillWidth: true
                            icon: "󰒃"
                            text: prefs.tr("clients")
                            accentColor: prefs.plugin.theme.surface0
                            textColor: prefs.plugin.theme.text
                            onClicked: prefs.plugin.main.studio("clients")
                        }
                        Repeater {
                            model: pane.modelData.fields
                            delegate: SettingsRow {
                                id: fieldRow
                                required property var modelData
                                readonly property var field: modelData
                                title: prefs.tr(field.key)
                                description: field.hint ? prefs.tr(field.hint) : ""
                                readonly property bool shown: prefs.fieldVisible(field)
                                property real progress: shown ? 1 : 0
                                visible: progress > 0
                                enabled: shown
                                clip: progress < 1
                                opacity: progress
                                Layout.preferredHeight: implicitHeight * progress
                                Behavior on progress {
                                    enabled: prefs.animatePages && pane.selected && prefs.duration > 0
                                    NumberAnimation { duration: Math.min(210,prefs.duration); easing.type: Easing.OutCubic }
                                }
                                wrapText: true
                                stackBelowWidth: 364
                                searchable: false

                                Loader {
                                    id: control
                                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                                    sourceComponent: fieldRow.field.key === "autoOpacity" ? opacityControl :
                                        fieldRow.field.swatches ? paletteControl :
                                        fieldRow.field.choices ? choiceControl :
                                        typeof fieldRow.field.initial === "number" ? numberControl : switchControl
                                }

                                Component {
                                    id: paletteControl
                                    Row {
                                        spacing: prefs.u(5)
                                        Repeater {
                                            model: fieldRow.field.swatches
                                            delegate: AbstractButton {
                                                id: swatch
                                                required property string modelData
                                                readonly property bool current: Options.read(prefs.plugin, "accent") === modelData
                                                width: prefs.u(23)
                                                height: width
                                                Accessible.name: prefs.tr(modelData)
                                                Accessible.checked: current
                                                hoverEnabled: true
                                                scale: pressed ? 0.91 : hovered ? 1.09 : 1
                                                Behavior on scale {
                                                    enabled: prefs.duration > 0
                                                    NumberAnimation { duration: Math.min(160,prefs.duration); easing.type: Easing.OutQuint }
                                                }
                                                onClicked: prefs.plugin.setSetting("accent", modelData)
                                                background: Rectangle {
                                                    radius: width / 2
                                                    color: prefs.plugin.theme[swatch.modelData]
                                                }
                                                contentItem: PluginIcon {
                                                    text: "󰄬"
                                                    opacity: swatch.current ? 1 : 0
                                                    scale: 0.75 + 0.25 * opacity
                                                    Behavior on opacity { NumberAnimation { duration: Math.min(145,prefs.duration); easing.type: Easing.OutQuad } }
                                                    color: prefs.plugin.theme.crust
                                                    font.pixelSize: prefs.u(16)
                                                }
                                                HoverHandler { cursorShape: Qt.PointingHandCursor }
                                            }
                                        }
                                    }
                                }
                                Component {
                                    id: choiceControl
                                    PluginDropdown {
                                        id: choice
                                        property var watcher: null
                                        Component.onCompleted: {
                                            if (settingKey === "provider" && prefs.detector) {
                                                watcher=prefs.detector;
                                                ++watcher.selectors;
                                            }
                                        }
                                        Component.onDestruction: if (watcher) --watcher.selectors
                                        onIsOpenChanged: if (isOpen) prefs.activeDropdown = choice
                                        onIsEditingChanged: if (isEditing) prefs.activeDropdown = choice
                                        plugin: prefs.plugin
                                        settingKey: fieldRow.field.key
                                        values: {
                                            if (settingKey === "taskPriority" && prefs.aiOff) return ["build","download"];
                                            if (settingKey !== "provider") return fieldRow.field.choices;
                                            const ai = prefs.detector;
                                            if (!ai) return [];
                                            return ai.selectable.includes(ai.provider) ? ai.selectable : [""].concat(ai.selectable);
                                        }
                                        enabled: settingKey !== "provider" || !!prefs.detector && prefs.detector.selectable.length > 0
                                        // Relabel after the SDK finishes the click. Replacing its
                                        // list synchronously destroys the delegate before it closes.
                                        Binding {
                                            target: choice
                                            property: "options"
                                            value: choice.values.map(key => prefs.choiceLabel(choice.settingKey, key))
                                            delayed: true
                                        }
                                        defaultValue: fieldRow.field.initial
                                        implicitWidth: prefs.u(settingKey === "language" ? 188 : 162)
                                        accentColor: prefs.accent
                                        baseColor: plugin.theme.surface0
                                        hoverColor: plugin.theme.surface1
                                        dropdownColor: plugin.theme.surface0
                                        Accessible.name: prefs.tr(settingKey)
                                    }
                                }
                                Component {
                                    id: numberControl
                                    PluginNumber {
                                        plugin: prefs.plugin
                                        settingKey: fieldRow.field.key
                                        defaultValue: fieldRow.field.initial
                                        from: fieldRow.field.min
                                        to: fieldRow.field.max
                                        stepSize: fieldRow.field.step || 1
                                        suffix: fieldRow.field.unit ? " " + prefs.tr(fieldRow.field.unit) : ""
                                        implicitWidth: prefs.u(144)
                                        accentColor: prefs.accent
                                        Accessible.name: prefs.tr(settingKey)
                                    }
                                }
                                Component {
                                    id: opacityControl
                                    RowLayout {
                                        id: opacityRow
                                        readonly property var host: prefs.plugin.main
                                        readonly property bool automatic: Options.read(prefs.plugin, "autoOpacity")
                                        spacing: prefs.u(8)
                                        PluginSlider {
                                            id: opacitySlider
                                            visible: !opacityRow.automatic && !!opacityRow.host
                                            implicitWidth: prefs.u(110)
                                            from: 0
                                            to: 100
                                            stepSize: 1
                                            accentColor: prefs.accent
                                            Accessible.name: prefs.tr("opacity")
                                            Binding on value {
                                                value: opacityRow.host ? opacityRow.host.design.opacity : 100
                                                when: !opacitySlider.isDragging
                                                restoreMode: Binding.RestoreNone
                                            }
                                            onMoved: val => opacityRow.host.setManualOpacity(val)
                                        }
                                        PluginText {
                                            text: Math.round(opacityRow.host ? opacityRow.host.design.opacity : prefs.plugin.theme.elementOpacity * 100) + " %"
                                            color: prefs.plugin.theme.subtext1
                                            Layout.preferredWidth: prefs.u(50)
                                            horizontalAlignment: Text.AlignRight
                                        }
                                        PluginSwitch {
                                            plugin: prefs.plugin
                                            settingKey: fieldRow.field.key
                                            defaultValue: opacityRow.automatic
                                            accentColor: prefs.accent
                                            Accessible.name: prefs.tr(settingKey)
                                        }
                                    }
                                }
                                Component {
                                    id: switchControl
                                    PluginSwitch {
                                        plugin: prefs.plugin
                                        settingKey: fieldRow.field.key
                                        defaultValue: fieldRow.field.initial
                                        accentColor: prefs.accent
                                        Accessible.name: prefs.tr(settingKey)
                                    }
                                }
                            }
                        }
                        PluginButton {
                            id: resetButton
                            Layout.alignment: Qt.AlignRight
                            text: prefs.tr("resetPage")
                            icon: "󰑐"
                            accentColor: prefs.plugin.theme.surface0
                            textColor: prefs.plugin.theme.subtext1
                            Accessible.role: Accessible.Button
                            Accessible.name: text
                            Accessible.onPressAction: clicked()
                            Keys.onReturnPressed: clicked()
                            Keys.onSpacePressed: clicked()
                            onClicked: {
                                for (const field of pane.modelData.fields)
                                    if (Options.read(prefs.plugin, field.key) !== field.initial)
                                        prefs.plugin.setSetting(field.key, field.initial);
                            }
                        }
                    }
                }
            }
        }
    }
}
