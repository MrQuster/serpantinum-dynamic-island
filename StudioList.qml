pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.sdk
import "Studio.js" as Design

ColumnLayout {
    id: list
    required property var studio
    readonly property bool tabs: studio.section === "tabs"
    readonly property string kind: tabs ? "tabs" : "parts"
    readonly property var rows: studio.draft[kind]
    readonly property var shown: rows.map((r,i)=>i).filter(i=>(!studio.m.aiOff || !["agent","chat"].includes(rows[i].key)) && (studio.m.activitiesEnabled || rows[i].key!=="tasks") && (studio.m.clipboardEnabled || rows[i].key!=="clipboard"))
    function u(n) {
        return studio.u(n);
    }
    spacing: u(6)
    StudioFields {
        Layout.fillWidth: true
        studio: list.studio
    }
    PluginText {
        Layout.fillWidth: true
        text: list.studio.t(list.tabs ? "dragTabs" : "dragParts")
        color: list.studio.theme.subtext0
        wrapMode: Text.Wrap
    }
    Repeater {
        model: list.rows.length
        delegate: Rectangle {
            id: row
            required property int index
            readonly property var entry: list.rows[index] || {}
            readonly property string key: entry.key || ""
            visible: list.shown.includes(index)
            readonly property int position: list.shown.indexOf(index)
            function moveBy(offset) {
                const dest = Design.clamp(position + offset, 0, list.shown.length - 1);
                list.studio.move(list.kind, index, list.shown[dest]);
            }
            readonly property real stride: height + list.spacing
            function edit(key, v) {
                list.studio.editRow(list.kind, index, key, v);
            }
            Layout.fillWidth: true
            implicitHeight: list.u(38)
            radius: list.studio.theme.borderRadius
            z: grip.pressed ? 2 : 0
            color: grip.pressed ? list.studio.theme.surface1 : over.hovered ? list.studio.theme.mantle : "transparent"
            HoverHandler { id: over }
            Behavior on color { ColorAnimation { duration: Math.min(145,list.studio.ms) } }
            scale: grip.pressed ? 0.988 : 1
            Behavior on scale { NumberAnimation { duration: Math.min(165, list.studio.ms); easing.type: Easing.OutQuint } }
            onKeyChanged: if (list.studio.ready && list.studio.ms > 0 && visible) settle.restart()
            NumberAnimation {
                id: settle
                target: row
                property: "opacity"
                from: 0.58
                to: 1
                duration: Math.min(list.studio.ms, 180)
                easing.type: Easing.OutCubic
            }
            transform: Translate {
                id: shift
            }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: list.u(9)
                anchors.rightMargin: list.u(9)
                spacing: list.u(list.studio.tiny ? 3 : 7)
                PluginIcon {
                    text: "󰇝"
                    color: list.studio.theme.subtext0
                    font.pixelSize: list.u(20)
                    MouseArea {
                        id: grip
                        anchors.fill: parent
                        anchors.margins: -list.u(6)
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        preventStealing: true
                        property real start
                        onPressed: ev => start = mapToItem(list, 0, ev.y).y
                        onPositionChanged: ev => {
                            if (pressed)
                                shift.y = mapToItem(list, 0, ev.y).y - start;
                        }
                        onCanceled: shift.y = 0
                        onReleased: {
                            const delta = Math.round(shift.y / row.stride);
                            shift.y = 0;
                            row.moveBy(delta);
                        }
                    }
                }
                PluginIcon {
                    text: row.entry.icon || Design.icons[row.key] || ""
                    font.pixelSize: list.u(18)
                    color: row.entry.mode === "off" ? list.studio.theme.subtext0 : list.studio.accent
                }
                PluginText {
                    Layout.fillWidth: true
                    visible: !list.tabs || !list.studio.narrow
                    text: list.studio.t(row.key)
                    elide: Text.ElideRight
                }
                PluginInput {
                    id: caption
                    visible: list.tabs
                    Layout.fillWidth: list.studio.narrow
                    implicitWidth: list.u(162)
                    maximumLength: 26
                    placeholderText: list.studio.t(row.key)
                    Binding on text {
                        value: row.entry.name || ""
                        when: !caption.hasFocus
                        restoreMode: Binding.RestoreNone
                    }
                    onTextEdited: v => row.edit("name", v)
                    onCleared: row.edit("name", "")
                }
                PluginInput {
                    id: glyph
                    visible: list.tabs
                    implicitWidth: list.u(list.studio.tiny ? 40 : 78)
                    maximumLength: 6
                    placeholderText: Design.icons[row.key] || ""
                    Binding on text {
                        value: row.entry.icon || ""
                        when: !glyph.hasFocus
                        restoreMode: Binding.RestoreNone
                    }
                    onTextEdited: v => row.edit("icon", v)
                    onCleared: row.edit("icon", "")
                }
                PluginDropdown {
                    visible: !list.tabs
                    implicitWidth: list.u(list.studio.tiny ? 87 : list.studio.narrow ? 114 : 174)
                    options: Design.groups.map(k => list.studio.t(k))
                    Binding on currentIndex {
                        value: Math.max(0, Design.groups.indexOf(row.entry.group))
                    }
                    onValueChanged: i => row.edit("group", Design.groups[i])
                }
                PluginDropdown {
                    implicitWidth: list.u(list.studio.tiny ? 85 : list.studio.narrow ? 105 : 142)
                    options: Design.modes.map(k => list.studio.t(k === "auto" ? "access_auto" : k))
                    Binding on currentIndex {
                        value: Math.max(0, Design.modes.indexOf(row.entry.mode))
                    }
                    onValueChanged: i => row.edit("mode", Design.modes[i])
                }
                Repeater {
                    model: [-1, 1]
                    delegate: IconAction {
                        required property int modelData
                        plugin: list.studio.plugin
                        label: list.studio.t(modelData < 0 ? "moveUp" : "moveDown")
                        icon: modelData < 0 ? "󰅃" : "󰅀"
                        size: list.u(list.studio.tiny ? 25 : 32)
                        enabled: row.position + modelData >= 0 && row.position + modelData < list.shown.length
                        onClicked: row.moveBy(modelData)
                    }
                }
            }
        }
    }
}
