pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.sdk
import "Chat.js" as Chat

AbstractButton {
    id: badge
    required property var m
    required property string outputName
    readonly property var ai: m.ai
    readonly property var api: m.plugin
    property bool full: false
    readonly property string app: ai.feedback ? ai.feedbackKey : ai.primary
    readonly property bool working: !ai.feedback && app !== "" && ai.clientState(app) === "busy"
    readonly property string statusText: ai.feedback ? badge.m.tr("ai_" + ai.feedback) :
        working ? badge.m.tr("busy") : badge.m.tr("recent")
    readonly property string title: (Chat.shortNames[app] || badge.m.tr("chat")) +
        (!ai.feedback && ai.activity.length > 1 ? " +" + (ai.activity.length - 1) : "")
    function u(n) { return Math.round(api.s(n)); }
    hoverEnabled: true
    implicitHeight: u(full ? 32 : 26)
    implicitWidth: full ? u(220) : u(31)
    Accessible.name: title + " · " + statusText
    padding: 0
    background: Rectangle {
        color: badge.hovered ? badge.api.theme.surface1 : badge.full ? "transparent" : badge.api.theme.surface0
        radius: height / 2
        Behavior on color { ColorAnimation { duration: Math.round(badge.m.motionMs * 0.5) } }
    }
    contentItem: RowLayout {
        spacing: badge.u(7)
        Item {
            Layout.preferredWidth: badge.u(23)
            Layout.preferredHeight: badge.u(23)
            Layout.alignment: Qt.AlignCenter
            Layout.leftMargin: badge.full ? badge.u(4) : 0
            PluginIcon {
                anchors.centerIn: parent
                text: badge.ai.feedback === "failed" ? "󰀦" : badge.ai.feedback ? "󰄬" : "󰚩"
                color: badge.ai.feedback === "failed" ? badge.api.theme.red :
                    badge.full && !badge.hovered ? badge.m.tint : badge.m.accent
                font.pixelSize: badge.u(17)
            }
            Rectangle {
                id: activityDot
                visible: !badge.ai.feedback
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: badge.u(7)
                height: width
                radius: width / 2
                color: badge.working ? badge.api.theme.green : badge.api.theme.peach
                SequentialAnimation on opacity {
                    running: badge.visible && badge.working && badge.m.motionMs > 0
                    loops: Animation.Infinite
                    NumberAnimation { from: 1; to: 0.35; duration: 600; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 0.35; to: 1; duration: 600; easing.type: Easing.InOutSine }
                    onRunningChanged: if (!running) activityDot.opacity = 1
                }
            }
        }
        PluginText {
            visible: badge.full
            Layout.fillWidth: true
            font.weight: Font.DemiBold
            text: badge.title
            elide: Text.ElideRight
            color: badge.hovered ? badge.api.theme.text : badge.m.foreground
        }
        PluginText {
            visible: badge.full
            text: badge.statusText
            elide: Text.ElideRight
            color: badge.hovered ? badge.api.theme.subtext1 : badge.m.secondary
            font.pixelSize: badge.u(11)
            Layout.rightMargin: badge.u(8)
        }
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    onClicked: { badge.m.panelOutput = badge.outputName; badge.ai.choose(badge.app); badge.m.showChat(); }
}
