pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.sdk
import "Options.js" as Options

SettingsPage {
    id: prefs
    property int section: 0
    readonly property var current: Options.pages[section]
    readonly property color accent: plugin.theme[Options.read(plugin, "accent")]
    spacing: u(10)
    function u(n) { return Math.round(plugin.s(n)); }
    function tr(key) { return plugin.t(key); }
    function fieldVisible(field) { return !field.when || Options.read(plugin, field.when); }

    RowLayout {
        Layout.fillWidth: true
        spacing: prefs.u(5)
        Repeater {
            model: Options.pages
            PluginButton {
                id: sectionButton
                required property int index
                required property var modelData
                readonly property bool current: index === prefs.section
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.minimumWidth: 0
                horizontalPadding: prefs.u(5)
                text: prefs.tr(modelData.key)
                textColor: current ? prefs.plugin.theme.crust : prefs.plugin.theme.text
                accentColor: current ? prefs.accent : prefs.plugin.theme.surface0
                Accessible.role: Accessible.PageTab
                Accessible.name: text
                Accessible.selected: current
                Accessible.onPressAction: clicked()
                Keys.onReturnPressed: clicked()
                Keys.onSpacePressed: clicked()
                onClicked: prefs.section = index
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: prefs.spacing
        opacity: sectionShift.alpha
        transform: PageSlide {
            id: sectionShift
            position: prefs.section
            ms: Options.motionMs(prefs.plugin)
            distance: prefs.u(22)
        }
        Repeater {
            model: prefs.current.fields
            delegate: RowLayout {
                id: fieldRow
                required property var modelData
                readonly property var field: modelData
                Layout.fillWidth: true
                spacing: prefs.u(10)
                visible: prefs.fieldVisible(field)

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: prefs.u(2)
                    PluginText {
                        Layout.fillWidth: true
                        text: prefs.tr(fieldRow.field.key)
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        font.pixelSize: prefs.u(13)
                    }
                    PluginText {
                        visible: !!fieldRow.field.hint
                        Layout.fillWidth: true
                        text: fieldRow.field.hint ? prefs.tr(fieldRow.field.hint) : ""
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        font.pixelSize: prefs.u(11)
                        color: prefs.plugin.theme.subtext0
                    }
                }

                Loader {
                    id: control
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    sourceComponent: fieldRow.field.swatches ? paletteControl :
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
                                scale: hovered ? 1.09 : 1
                                onClicked: prefs.plugin.setSetting("accent", modelData)
                                background: Rectangle {
                                    radius: width / 2
                                    color: prefs.plugin.theme[swatch.modelData]
                                }
                                contentItem: PluginIcon {
                                    text: swatch.current ? "󰄬" : ""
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
                        plugin: prefs.plugin
                        settingKey: fieldRow.field.key
                        values: fieldRow.field.choices
                        options: values.map(key => prefs.tr(key))
                        defaultValue: fieldRow.field.initial
                        implicitWidth: prefs.u(162)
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
                for (const field of prefs.current.fields)
                    if (Options.read(prefs.plugin, field.key) !== field.initial)
                        prefs.plugin.setSetting(field.key, field.initial);
            }
        }
    }

}
