pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.sdk

ColumnLayout {
    id: panel
    required property var m
    required property int limit
    readonly property var rows: m.live.panelRows
    property var selected: null
    function inspect(row) {
        if (!row || row.source!=="agent" || !m.live.linksAllowed ||
                !rows.some(r=>r.id===row.id)) return;
        m.live.remember(row);
        selected=row;
    }
    readonly property bool permitted: !!selected && m.live.linksAllowed &&
        (!!selected.thread || m.ai.watching) && m.expanded && !m.preferencesOpen &&
        m.page==="tasks" && (!!selected.thread || m.ai.installed(selected.client) || !!m.ai.connection(selected.client))
    // Destroy the reader synchronously. Clear selection outside the binding
    // evaluation; late callbacks cannot affect a newly selected task.
    onPermittedChanged: if (!permitted && selected) {
        const old=selected;
        Qt.callLater(function() {
            if (panel && panel.selected===old) panel.selected=null;
        });
    }
    opacity: slide.alpha
    transform: PageSlide {
        id: slide
        ms: panel.m.motionMs
        distance: panel.u(16)
        position: panel.permitted ? 1 : 0
    }
    Loader {
        id: detail
        Layout.fillWidth: true
        visible: active
        active: panel.permitted
        sourceComponent: TaskConversation {
            m: panel.m
            limit: panel.limit
            task: panel.selected || ({})
            onBack: panel.selected=null
        }
    }
    function u(n) { return Math.round(m.plugin.s(n)); }
    spacing: u(9)
    RowLayout {
        visible: !panel.permitted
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
        visible: !panel.permitted && !panel.rows.length
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        text: panel.m.tr("noTasks")
        color: panel.m.secondary
        wrapMode: Text.Wrap
    }
    ListView {
        id: list
        visible: !panel.permitted && count>0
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
            readonly property bool agent: task?.source==="agent"
            objectName: agent ? "agentTask"+index : ""
            activeFocusOnTab: agent
            Accessible.role: agent ? Accessible.Button : Accessible.StaticText
            Accessible.name: task ? panel.m.live.label(task) : ""
            Accessible.onPressAction: panel.inspect(task)
            Keys.onReturnPressed: if (agent) panel.inspect(task)
            Keys.onSpacePressed: if (agent) panel.inspect(task)
            HoverHandler { id: hover; enabled: card.agent; cursorShape: Qt.PointingHandCursor }
            TapHandler {
                enabled: card.agent
                acceptedButtons: Qt.LeftButton
                property string captured: ""
                onPressedChanged: if (pressed) captured=card.task.id
                onTapped: if (card.task?.id===captured) panel.inspect(card.task)
            }
            color: hover.hovered || activeFocus ? panel.m.plugin.theme.surface1 : panel.m.buttonColor
            Behavior on color { ColorAnimation { duration: Math.round(panel.m.motionMs*0.5) } }
            PluginIcon {
                anchors.right: parent.right
                anchors.rightMargin: panel.u(8)
                anchors.verticalCenter: parent.verticalCenter
                visible: card.agent
                text: "󰅂"
                color: panel.m.secondary
                font.pixelSize: panel.u(14)
            }
            LiveRow {
                anchors.fill: parent
                anchors.margins: panel.u(10)
                anchors.rightMargin: panel.u(card.agent?28:10)
                task: card.task
                m: panel.m
                animate: card.y+card.height>list.contentY && card.y<list.contentY+list.height
            }
        }
    }
}
