pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.sdk
import "Tasks.js" as Tasks

Item {
    id: line
    required property var m
    required property var task
    property int extra: 0
    property int ms: m.motionMs
    property bool animate: true
    readonly property var entry: task || ({})
    readonly property var theme: m.plugin.theme
    readonly property color tint: entry.state==="taskError" ? theme.red : entry.state==="complete" ? theme.green :
        entry.state==="paused" || entry.state==="waiting" ? theme.subtext0 : m.accent
    readonly property string name: task ? m.live.label(task) : ""
    readonly property string detail: task ? m.live.detail(task) : ""
    function u(n) { return Math.round(m.plugin.s(n)); }
    Accessible.name: name + " · " + detail
    Accessible.role: Accessible.StaticText
    implicitHeight: u(32)
    RowLayout {
        anchors.fill: parent
        spacing: line.u(9)
        PluginIcon {
            visible: line.entry.source!=="agent"
            text: Tasks.icon(line.entry)
            color: line.tint
            font.pixelSize: line.u(18)
        }
        BrandIcon {
            visible: line.entry.source==="agent"
            brand: line.entry.brand || ""
            ink: line.m.foreground
            size: line.u(19)
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 1
            spacing: line.u(4)
            RowLayout {
                Layout.fillWidth: true
                spacing: line.u(6)
                PluginText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 1
                    textFormat: Text.PlainText
                    text: line.name
                    color: line.m.foreground
                    font.weight: Font.DemiBold
                    font.pixelSize: line.u(12)
                    elide: Text.ElideMiddle
                }
                PluginText {
                    Layout.maximumWidth: Math.max(1,line.width*0.52)
                    textFormat: Text.PlainText
                    text: line.detail
                    color: line.theme.subtext1
                    font.pixelSize: line.u(11)
                    elide: Text.ElideLeft
                }
            }
            LiveProgress {
                task: line.task
                ms: line.ms
                tint: line.tint
                animate: line.animate
                Layout.fillWidth: true
                implicitHeight: Math.max(2,line.u(3))
                color: line.theme.surface1
            }
        }
        Row {
            visible: line.extra>0 && line.width>=line.u(246)
            spacing: line.u(5)
            Repeater {
                model: line.extra>0 ? line.m.live.companions : []
                BrandIcon {
                    required property var modelData
                    ink: line.m.foreground
                    brand: modelData.brand || ""
                    size: line.u(15)
                }
            }
        }
        PluginText {
            visible: line.extra>0
            text: "+"+line.extra
            color: line.tint
            font.pixelSize: line.u(12)
        }
    }
}
