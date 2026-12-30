pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Io
import qs.sdk

ColumnLayout {
    id: view
    required property var m
    required property int limit
    required property var task
    signal back()
    objectName: "linkedTask"
    readonly property var ai: m.ai
    readonly property bool local: !!task.thread
    readonly property bool live: local ? ai.busy && ai.requestThread===task.thread :
        !!task.session && ai.watching && (ai.providers[task.client]?.sessions || []).includes(task.session)
        && (ai.providers[task.client].activity || ai.providers[task.client].state)==="busy"
    readonly property bool readable: !local && !!task.session && ai.watching &&
        m.live.linksAllowed && ai.installed(task.client)
    readonly property var messages: {
        if (!local) return readable && frame ? frame.rows : [];
        const rows = ai.threads[task.thread] || [];
        return live && ai.answer ? rows.concat([{role:"assistant",text:ai.answer}]) : rows;
    }
    property var frame: null
    readonly property string state: {
        if (live) return "busy";
        if (!local) return frame?.final || "recent";
        const last=messages[messages.length-1];
        if (last?.role==="assistant") return "complete";
        if (last?.role!=="status") return "recent";
        return last.text==="stopped" ? "ai_stopped" : last.text==="handoff" ? "ai_handoff" : "taskError";
    }
    function u(n) { return Math.round(m.plugin.s(n)); }
    function receive(line) {
        if (!readable) return;
        try {
            const data=JSON.parse(line);
            if (data.client===task.client && data.session===task.session && Array.isArray(data.rows))
                frame=data;
        } catch (_) { frame={rows:[],error:true}; }
    }
    // The loader owns one immutable selection. Closing, locking, changing
    // output or revoking monitoring destroys the reader and its transcript.
    Process {
        id: reader
        command: ["python3","-B",view.m.plugin.path+"/task_history.py"]
        stdinEnabled: true
        running: view.readable
        onStarted: {
            if (!view.readable) { signal(15); return; }
            write(JSON.stringify({client:view.task.client,session:view.task.session})+"\n");
        }
        stdout: SplitParser { onRead: line=>view.receive(line) }
        onExited: if (view.readable) view.frame={rows:[],error:true}
    }
    spacing: u(8)
    RowLayout {
        Layout.fillWidth: true
        IconAction {
            objectName: "taskBack"
            plugin: view.m.plugin
            label: view.m.tr("backSettings")
            icon: "󰅁"
            onClicked: view.back()
        }
        BrandIcon { brand:view.task.brand || ""; ink:view.m.foreground; size:view.u(19) }
        PluginText {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            textFormat: Text.PlainText
            text: view.task.title || ""
            color: view.m.foreground
            font.weight: Font.DemiBold
            elide: Text.ElideMiddle
        }
        PluginButton {
            objectName: "taskNewChat"
            text: view.m.tr("newChat")
            icon: "󰐕"
            visible: view.m.canOpen("chat")
            maxTextWidth: view.u(116)
            accentColor: view.m.buttonColor
            textColor: view.m.foreground
            onClicked: {
                if (!view.m.canOpen("chat")) return;
                view.m.live.detachChat();
                view.m.showPage("chat");
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        PluginText {
            text: view.m.tr(view.state)
            color: view.live ? view.m.accent : view.m.secondary
            font.pixelSize: view.u(12)
        }
        LiveProgress {
            visible: view.live
            Layout.fillWidth: true
            implicitHeight: view.u(3)
            task: ({state:view.state})
            ms: view.m.motionMs
            tint: view.m.accent
            color: view.m.buttonColor
        }
        Item { Layout.fillWidth: true; visible: !view.live }
        PluginButton {
            objectName: "taskResume"
            visible: view.local && view.task.original===view.ai.thread && view.m.canOpen("chat")
            text: view.m.tr("chat")
            accentColor: view.m.buttonColor
            textColor: view.m.foreground
            onClicked: if (view.m.live.restoreChat(view.task)) view.m.showPage("chat")
        }
    }
    ListView {
        id: transcript
        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(view.u(64),Math.min(view.u(290),view.limit-view.u(126)))
        visible: count>0
        clip: true
        spacing: view.u(8)
        boundsBehavior: Flickable.StopAtBounds
        model: view.messages
        ScrollBar.vertical: ScrollBar {}
        property bool follow: true
        onMovementEnded: follow=atYEnd
        onContentHeightChanged: if (follow && !moving) Qt.callLater(function() {
            if (transcript && transcript.follow) transcript.positionViewAtEnd();
        })
        delegate: Item {
            id: bubble
            required property var modelData
            readonly property bool own: modelData.role==="user"
            width: transcript.width-view.u(10)
            height: message.implicitHeight+view.u(own?14:4)
            Rectangle {
                anchors.right: parent.right
                visible: bubble.own
                color: view.m.buttonColor
                height: parent.height
                width: message.width+view.u(20)
                radius: view.u(14)
            }
            TextEdit {
                id: message
                x: bubble.own ? parent.width-width-view.u(10) : 0
                y: view.u(bubble.own?7:2)
                width: bubble.own ? Math.min(implicitWidth,parent.width*0.82) : parent.width
                readOnly: true
                selectByMouse: true
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                font.family: view.m.plugin.theme.fontFamily
                font.pixelSize: view.u(13)
                color: view.m.foreground
                text: bubble.modelData.role==="status" ? view.m.tr("ai_"+bubble.modelData.text) : bubble.modelData.text
            }
        }
    }
    PluginText {
        Layout.fillWidth: true
        visible: !view.local || !view.messages.length
        text: view.m.tr(view.readable && !view.frame ? "checking" :
            view.messages.length ? "taskReadOnly" : "taskNoHistory")
        color: view.m.secondary
        font.pixelSize: view.u(12)
        wrapMode: Text.Wrap
    }
}
