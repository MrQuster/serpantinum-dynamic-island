pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.sdk
import "Notice.js" as Notice

ColumnLayout {
    id: message
    required property var m
    required property int limit
    readonly property var api: m.plugin
    // Hold the exact notification that the user opened, even if another
    // notification arrives while they compose a reply.
    property var entry: null
    readonly property bool live: Notice.live(m.preview, entry)
    readonly property bool replyAllowed: Notice.replyAllowed(m.preview, entry, api.notifications)
    readonly property var defaultAction: Notice.defaultAction(m.preview, entry)
    onLiveChanged: if (!live) {
        entry = null;
        if (reply) reply.clear();
    }
    property bool sent: false
    function u(n) { return Math.round(api.s(n)); }
    function answer() {
        if (!replyAllowed || sent || !reply.text.trim()) return;
        try {
            entry.sendInlineReply(reply.text.trim());
            if (reply) reply.clear();
            sent = true;
        } catch (_) {
            // Keep the draft for retry; never claim successful delivery.
        }
    }
    Component.onCompleted: if (m.preview) entry = m.notification
    spacing: u(10)
    PluginText {
        Layout.fillWidth: true
        color: message.m.foreground
        font.weight: Font.DemiBold
        textFormat: Text.PlainText
        elide: Text.ElideRight
        text: message.sent ? message.api.t("replySent") : !message.live ? message.api.t("expired")
            : [message.entry.appName, message.entry.summary].filter(s => !!s).join(" · ")
    }
    Flickable {
        visible: message.live && !message.sent
        Layout.fillWidth: true
        implicitHeight: Math.max(0, Math.min(message.limit - message.u(100), contentHeight))
        contentHeight: textBody.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        PluginText {
            id: textBody
            color: message.m.secondary
            textFormat: Text.PlainText
            text: message.live ? String(message.entry.body || "") : ""
            width: parent.width - message.u(10)
            wrapMode: Text.Wrap
        }
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
    }
    RowLayout {
        Layout.fillWidth: true
        visible: message.replyAllowed && !message.sent
        TextField {
            id: reply
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            implicitHeight: message.u(34)
            leftPadding: message.u(12)
            rightPadding: leftPadding
            placeholderText: message.api.t("reply")
            color: message.api.theme.text
            placeholderTextColor: message.api.theme.subtext0
            selectionColor: message.m.accent
            selectedTextColor: message.api.theme.crust
            font.family: message.api.theme.fontFamily
            font.pixelSize: message.u(13)
            background: Rectangle { radius: message.u(12); color: message.api.theme.surface0 }
            onAccepted: message.answer()
        }
        IconAction {
            id: replyAction
            label: message.api.t("reply")
            plugin: message.api
            icon: "󰁝"
            primary: true
            enabled: !!reply.text.trim()
            onClicked: message.answer()
        }
    }
    PluginButton {
        visible: !!message.defaultAction && !message.sent
        text: message.api.t("openInApp")
        accentColor: message.api.theme.surface0
        textColor: message.api.theme.text
        onClicked: {
            if (message.defaultAction) message.defaultAction.invoke();
            message.m.expanded = false;
        }
    }
}
