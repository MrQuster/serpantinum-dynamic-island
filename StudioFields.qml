pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.sdk
import qs.reusables
import "Studio.js" as Design

ColumnLayout {
    id: fields
    required property var studio
    readonly property var d: studio.draft
    readonly property var theme: studio.theme
    readonly property var keys: Design.controls[studio.section] || []
    function u(n) {
        return studio.u(n);
    }
    spacing: u(10)
    RowLayout {
        visible: fields.studio.section === "display"
        Layout.fillWidth: true
        PluginDropdown {
            id: outputs
            readonly property var names: fields.studio.outputNames
            options: [fields.studio.t("allScreens")].concat(names.slice(1))
            currentIndex: Math.max(0, names.indexOf(fields.studio.output))
            enabled: !fields.studio.dirty
            onValueChanged: index => fields.studio.loadOutput(names[index])
        }
        PluginButton {
            enabled: !!fields.studio.output && !fields.studio.dirty
            text: fields.studio.t("inherit")
            onClicked: {
                fields.studio.m.saveDesign(fields.studio.output, null);
                Qt.callLater(() => { if (fields && fields.studio) fields.studio.loadOutput(fields.studio.output); });
            }
        }
    }
    SettingsRow {
        visible: fields.studio.section === "paint"
        title: fields.studio.t("autoOpacity") + (fields.studio.m.autoOpacity
            ? " · " + Math.round(fields.theme.elementOpacity * 100) + " %" : "")
        wrapText: true
        stackBelowWidth: 364
        searchable: false
        PluginSwitch {
            plugin: fields.studio.plugin
            settingKey: "autoOpacity"
            defaultValue: fields.studio.m.autoOpacity
            accentColor: fields.studio.accent
            Accessible.name: fields.studio.t(settingKey)
        }
    }
    Repeater {
        model: fields.keys
        delegate: SettingsRow {
            id: row
            required property string modelData
            readonly property string key: modelData
            readonly property var value: fields.d[key]
            readonly property var limits: Design.ranges[key]
            visible: !fields.studio.m.autoOpacity || (row.key !== "opacity" && row.key !== "frost")
            title: fields.studio.t(row.key)
            wrapText: true
            stackBelowWidth: 364
            searchable: false
            Loader {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                sourceComponent: row.limits ? number : Design.enums[row.key] ? choice : Design.colors.includes(row.key) ? colorsPanel : toggle
            }
            Component {
                id: toggle
                PluginSwitch {
                    accentColor: fields.studio.accent
                    Binding on checked {
                        value: !!row.value
                    }
                    onToggled: state => fields.studio.change(row.key, state)
                }
            }
            Component {
                id: choice
                PluginDropdown {
                    id: combo
                    implicitWidth: fields.u(fields.studio.narrow ? 155 : 219)
                    readonly property var availableValues: Design.enums[row.key].filter(s=>(!fields.studio.m.aiOff || s!=="chat") && (fields.studio.m.activitiesEnabled || s!=="tasks") && (fields.studio.m.clipboardEnabled || s!=="clipboard"))
                    options: availableValues.map(key => fields.studio.t(key))
                    Binding on currentIndex {
                        value: availableValues.indexOf(row.value)
                    }
                    onValueChanged: idx => fields.studio.change(row.key, availableValues[idx])
                }
            }
            Component {
                id: number
                RowLayout {
                    spacing: fields.u(16)
                    PluginSlider {
                        id: slider
                        visible: !fields.studio.narrow
                        implicitWidth: fields.u(174)
                        from: row.limits[0]
                        to: row.limits[1]
                        accentColor: fields.studio.accent
                        Binding on value {
                            value: row.value
                            when: !slider.isDragging
                            restoreMode: Binding.RestoreNone
                        }
                        onMoved: val => fields.studio.change(row.key, Math.round(val))
                    }
                    PluginNumber {
                        id: num
                        from: row.limits[0]
                        to: row.limits[1]
                        stepSize: 1
                        suffix: ["opacity", "frost", "bounce", "smoothness"].includes(row.key) ? " %" : row.key === "speed" ? " ms" : " px"
                        implicitWidth: fields.u(142)
                        Binding on value {
                            value: row.value
                            when: !num.isEditing
                            restoreMode: Binding.RestoreNone
                        }
                        onTriggered: fields.studio.change(row.key, value)
                    }
                }
            }
            Component {
                id: colorsPanel
                RowLayout {
                    spacing: fields.u(6)
                    Repeater {
                        model: ["#101114", "#ffffff", "#88b9ff", "#77dbc5", "#c5a6ff", "#fd9eaa", "#ffd890"]
                        delegate: Rectangle {
                            id: chip
                            required property string modelData
                            scale: tap.pressed ? 0.9 : tap.containsMouse ? 1.1 : 1
                            Behavior on scale {
                                enabled: fields.studio.ms > 0
                                NumberAnimation { duration: Math.min(165, fields.studio.ms); easing.type: Easing.OutQuint }
                            }
                            visible: !fields.studio.narrow
                            width: fields.u(22)
                            height: width
                            radius: width / 2
                            color: modelData
                            PluginIcon {
                                anchors.centerIn: parent
                                text: "󰄬"
                                opacity: String(row.value).toLowerCase() === chip.modelData ? 1 : 0
                                scale: 0.75 + 0.25 * opacity
                                Behavior on opacity { NumberAnimation { duration: Math.min(145, fields.studio.ms); easing.type: Easing.OutQuad } }
                                color: parent.modelData === "#101114" ? "white" : "black"
                            }
                            MouseArea {
                                id: tap
                                hoverEnabled: true
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: fields.studio.change(row.key, parent.modelData)
                            }
                        }
                    }
                    PluginInput {
                        id: hex
                        implicitWidth: fields.u(108)
                        maximumLength: 7
                        placeholderText: "#RRGGBB"
                        Binding on text {
                            value: row.value
                            when: !hex.hasFocus
                            restoreMode: Binding.RestoreNone
                        }
                        onTextEdited: t => {
                            if (/^#[0-9a-f]{6}$/i.test(t) || !t)
                                fields.studio.change(row.key, t);
                        }
                        onCleared: fields.studio.change(row.key, "")
                    }
                    IconAction {
                        plugin: fields.studio.plugin
                        label: fields.studio.t("inherit")
                        icon: "󰑐"
                        onClicked: fields.studio.change(row.key, "")
                    }
                }
            }
        }
    }
}
