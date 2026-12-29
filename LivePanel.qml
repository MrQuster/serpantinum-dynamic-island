pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.sdk

ColumnLayout {
    id: panel
    required property var m
    required property int limit
    readonly property var rows: m.live.rows
    function u(n) { return Math.round(m.plugin.s(n)); }
    spacing: u(9)
    RowLayout {
        Layout.fillWidth: true
        PluginText {
            Layout.fillWidth: true
            text: panel.m.tr("tasks") + " · " + panel.rows.length
            color: panel.m.foreground
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        PluginButton {
            text: panel.m.tr("signals")
            icon: "󰒓"
            accentColor: panel.m.buttonColor
            textColor: panel.m.foreground
            onClicked: panel.m.showSettings(false,"signals")
        }
    }
    PluginText {
        visible: !panel.rows.length
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        text: panel.m.tr("noTasks")
        color: panel.m.secondary
        wrapMode: Text.Wrap
    }
    ListView {
        id: list
        visible: count>0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(1,Math.min(panel.limit-panel.u(54),count*panel.u(60)-spacing))
        clip: true
        spacing: panel.u(6)
        model: panel.rows.length
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        delegate: Rectangle {
            id: card
            required property int index
            readonly property var task: panel.rows[index] || null
            width: list.width-(list.contentHeight>list.height?panel.u(9):0)
            height: panel.u(54)
            radius: panel.m.plugin.theme.borderRadius
            color: panel.m.buttonColor
            LiveRow {
                anchors.fill: parent
                anchors.margins: panel.u(10)
                task: card.task
                m: panel.m
                animate: card.y+card.height>list.contentY && card.y<list.contentY+list.height
            }
        }
    }
}
