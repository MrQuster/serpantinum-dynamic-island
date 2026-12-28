pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.sdk
import "Players.js" as Players

ListView {
    id: sources
    required property var plugin
    required property var m
    signal chosen()
    function u(n) { return Math.round(plugin.s(n)); }
    spacing: u(5)
    implicitHeight: Math.min(3, count) * u(46) + Math.max(0, Math.min(3, count) - 1) * spacing
    model: [null].concat(m.players)
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar { policy: sources.count > 3 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff }
    delegate: AbstractButton {
        id: sourceOption
        required property var modelData
        readonly property string bus: modelData ? modelData.dbusName : ""
        readonly property bool selected: sources.m.selected === bus
        width: sources.width - (sources.count > 3 ? sources.u(10) : 0)
        height: sources.u(46)
        text: modelData ? Players.name(modelData) : sources.m.tr("auto")
        hoverEnabled: true
        onClicked: {
            sources.m.selected = bus;
            sources.chosen();
        }
        background: Rectangle {
            radius: sources.plugin.theme.borderRadius
            color: sourceOption.selected ? sources.m.accent
                : sourceOption.hovered ? sources.plugin.theme.surface1 : sources.plugin.theme.surface0
        }
        contentItem: RowLayout {
            spacing: sources.u(9)
            PluginIcon {
                color: sourceOption.selected ? sources.plugin.theme.crust : sources.plugin.theme.text
                text: !sourceOption.modelData ? "󰁪" : sourceOption.modelData.isPlaying ? "󰐊" : "󰏤"
                Layout.leftMargin: sources.u(10)
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                PluginText {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    text: sourceOption.text
                    font.weight: Font.DemiBold
                    font.pixelSize: sources.u(13)
                    elide: Text.ElideRight
                    color: sourceOption.selected ? sources.plugin.theme.crust : sources.plugin.theme.text
                }
                PluginText {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    text: sourceOption.modelData ? String(sourceOption.modelData.trackTitle || "") : ""
                    visible: text !== ""
                    font.pixelSize: sources.u(11)
                    elide: Text.ElideRight
                    color: sourceOption.selected ? sources.plugin.theme.crust : sources.plugin.theme.subtext0
                }
            }
            PluginIcon {
                visible: sourceOption.selected
                text: "󰄬"
                color: sources.plugin.theme.crust
                Layout.rightMargin: sources.u(12)
            }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
    }
}
