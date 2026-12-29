pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.sdk
import "Chat.js" as Chat

ColumnLayout {
    id: chat
    required property var m
    required property int limit
    readonly property var ai: m.ai
    readonly property var api: m.plugin
    readonly property string issue: !ai.allowed ? "blockedHint" : ai.monitorError ? "ai_" + ai.monitorError :
        !ai.present ? (ai.scanned ? (ai.selectable.length ? "chooseAI" : "noClients") : "checking") :
        ai.apiSelected && !ai.model ? "manualModel" :
        ai.clientState(ai.provider)==="noChat" ? "noChat" :
        !ai.online && ai.provider !== "ollama" ? "networkHint" :
        ai.clientState(ai.provider) === "needsAgy" ? "ai_needsAgy" :
        ai.clientState(ai.provider) === "missing" ? "missingHint" : ""
    readonly property bool handoff: ai.handoff
    property bool picking: false
    property string accessStage: ""
    property string grantClient: ""
    property string pendingText: ""
    readonly property bool choosingAccess: accessStage !== ""
    readonly property string mode: ai.access
    function dismissAccess() {
        accessStage = "";
        pendingText = "";
        grantClient = "";
    }
    function chooseAccess(choice) {
        if (!ai.supportsAccess || ai.busy) return;
        if (accessStage === "settings") {
            if (choice === "full" && mode !== "full") {
                grantClient = ai.provider;
                accessStage = "remember";
                return;
            }
            dismissAccess();
            ai.preferAccess(choice);
            input.forceActiveFocus();
            return;
        }
        if (accessStage === "remember") {
            if (choice === "approve" && grantClient === ai.provider)
                ai.setAccess(ai.provider, "full", grantClient);
            dismissAccess();
            input.forceActiveFocus();
            return;
        }
        if (!pendingText || pendingText !== input.text || !ai.canSend) { dismissAccess(); return; }
        if (accessStage === "ask") {
            if (choice === "full") { accessStage = "confirm"; return; }
            if (choice === "chat" || choice === "auto") submit(choice);
        } else if (accessStage === "confirm" && choice === "approve") {
            submit("full");
        }
    }
    property bool confirming: false
    property bool argvConfirmed: false
    function u(n) { return Math.round(api.s(n)); }
    function focusInput() {
        picking = false;
        dismissAccess();
        input.forceActiveFocus();
    }
    function send() {
        if (choosingAccess || picking || !ai.canSend || !input.text.trim() || input.length > 8000) return;
        if (handoff && !argvConfirmed) {
            argvConfirmed = true;
            return;
        }
        if (mode === "ask") {
            pendingText = input.text;
            accessStage = "ask";
            return;
        }
        submit(mode);
    }
    function submit(choice) {
        const grant = choice === "full" && accessStage === "confirm" && pendingText === input.text;
        if (ai.send(input.text, handoff && argvConfirmed, choice, grant)) {
            dismissAccess();
            argvConfirmed = false;
            input.clear();
            transcript.follow = true;
            scrollEnd();
        }
    }
    function scrollEnd() {
        Qt.callLater(function() {
            if (transcript.follow)
                transcript.contentY = Math.max(0, transcript.contentHeight - transcript.height);
        });
    }
    // Coalesce stream updates before laying out a long, selectable answer.
    // Assistant retains every chunk, even while this panel is hidden.
    function showAnswer() {
        liveReply.text = visible && ai.current ? ai.answer : "";
        if (visible) scrollEnd();
    }
    Timer { id: streamFrame; interval: 32; onTriggered: chat.showAnswer() }
    spacing: u(9)
    onVisibleChanged: { argvConfirmed = false; if (!visible) dismissAccess(); showAnswer(); }
    onPickingChanged: if (picking) dismissAccess()
    Connections {
        target: chat.ai
        function onSupportsAccessChanged() { chat.dismissAccess(); }
        function onCanSendChanged() { if (!chat.ai.canSend) chat.dismissAccess(); }
        function onThreadChanged() {
            chat.dismissAccess();
            if (!chat.picking) chatShift.enter(1);
            chat.confirming = false;
            chat.argvConfirmed = false;
            input.text = chat.ai.drafts[chat.ai.thread] || "";
            transcript.follow = true;
            chat.scrollEnd();
        }
        function onRestored() {
            if (!input.text) input.text = chat.ai.draft;
            chat.scrollEnd();
        }
        function onResetInput() { input.clear(); }
        function onDraftChanged() {
            if (!input.activeFocus && input.text !== chat.ai.draft) input.text = chat.ai.draft;
        }
        function onCurrentChanged() { chat.showAnswer(); }
        function onScrolled() {
            if (!chat.visible) return;
            if (!chat.ai.current) chat.showAnswer();
            else if (!streamFrame.running) streamFrame.start();
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: chat.u(6)
        BrandIcon {
            visible: chat.ai.present
            brand: chat.ai.brand(chat.ai.provider)
            size: chat.u(20)
            ink: chat.m.foreground
        }
        PluginButton {
            id: providersButton
            objectName: "providersButton"
            enabled: !chat.ai.busy && !chat.choosingAccess
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: chat.ai.name(chat.ai.provider,!!chat.ai.model) + (chat.ai.present ? " · " + (chat.ai.model || chat.m.tr("autoModel")) : "")
            maxTextWidth: Math.max(chat.u(80), width - chat.u(56))
            icon: chat.picking ? "󰅃" : "󰅀"
            accentColor: chat.api.theme.surface0
            textColor: chat.api.theme.text
            onClicked: { chat.picking = !chat.picking; chat.confirming = false; }
        }
        PluginButton {
            id: newChat
            visible: !chat.picking && !chat.choosingAccess && !chat.ai.current
            enabled: !!(chat.ai.rows.length || chat.ai.draft)
            icon: chat.confirming ? "󰄬" : "󰐕"
            text: chat.m.tr(chat.confirming ? "clearChat" : "newChat")
            horizontalPadding: chat.u(10)
            accentColor: chat.confirming ? chat.api.theme.red : chat.api.theme.surface0
            textColor: chat.confirming ? chat.api.theme.crust : chat.api.theme.text
            onClicked: {
                if (chat.confirming) { chat.dismissAccess(); chat.ai.clear(); chat.confirming = false; }
                else { chat.confirming = true; confirmTimeout.restart(); }
            }
        }
        Timer { id: confirmTimeout; interval: 3500; onTriggered: chat.confirming = false }
    }
    ColumnLayout {
        Layout.fillWidth: true
        spacing: chat.spacing
        opacity: chatShift.alpha
        transform: PageSlide {
            id: chatShift
            position: chat.picking ? 1 : chat.choosingAccess ? 2 : 0
            ms: chat.m.motionMs
            distance: chat.u(16)
            vertical: true
        }
        Loader {
            active: chat.picking
            visible: active
            Layout.fillWidth: true
            sourceComponent: ProviderPicker {
                m: chat.m
                onAccepted: chat.picking = false
            }
        }

        Loader {
            active: chat.choosingAccess
            visible: active
            Layout.fillWidth: true
            sourceComponent: AccessPicker {
                m: chat.m
                selected: chat.mode
                stage: chat.accessStage
                prompt: chat.pendingText
                onDismiss: chat.dismissAccess()
                onChoose: choice => chat.chooseAccess(choice)
            }
        }
        PluginButton {
            id: otherActivity
            visible: !chat.picking && !chat.choosingAccess && !chat.ai.busy && chat.ai.activity.some(key => key !== chat.ai.provider)
            readonly property string other: chat.ai.activity.find(key => key !== chat.ai.provider) || ""
            BrandIcon {
                anchors.left: parent.left
                anchors.leftMargin: chat.u(10)
                anchors.verticalCenter: parent.verticalCenter
                brand: chat.ai.brand(otherActivity.other)
                size: chat.u(17)
                ink: chat.m.foreground
            }
            maxTextWidth: Math.max(1,width-chat.u(64))
            text: other ? chat.ai.name(other) + " · " + chat.m.tr(chat.ai.clientState(other)) : ""
            Layout.fillWidth: true
            accentColor: chat.api.theme.surface0
            textColor: chat.m.accent
            onClicked: chat.ai.choose(other)
        }

        Flickable {
            id: transcript
            property bool follow: true
            visible: !chat.picking && !chat.choosingAccess
            Layout.fillWidth: true
            implicitHeight: Math.max(chat.u(76), Math.min(chat.u(214), chat.limit - composer.height - chat.u(otherActivity.visible ? 156 : 115)))
            contentWidth: width
            contentHeight: Math.max(height, messages.implicitHeight)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            onMovementEnded: follow = atYEnd
            onContentHeightChanged: chat.scrollEnd()
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            ColumnLayout {
                visible: !chat.ai.rows.length && !chat.ai.current
                anchors.centerIn: parent
                width: parent.width - chat.u(36)
                spacing: chat.u(6)
                BrandIcon {
                    Layout.alignment: Qt.AlignHCenter
                    visible: transcript.height > chat.u(102)
                    brand: chat.ai.brand(chat.ai.provider)
                    size: chat.u(30)
                    ink: chat.m.foreground
                }
                PluginText {
                    Layout.fillWidth: true
                    text: chat.ai.present ? chat.ai.name(chat.ai.provider) + " · " + chat.m.tr(chat.ai.clientState(chat.ai.provider)) : chat.m.tr("chat")
                    horizontalAlignment: Text.AlignHCenter
                    font.weight: Font.DemiBold
                    color: chat.m.foreground
                    font.pixelSize: chat.u(14)
                    elide: Text.ElideRight
                }
                PluginText {
                    Layout.fillWidth: true
                    text: chat.m.tr(chat.issue || (chat.handoff ? "handoffHint" : chat.m.option("saveHistory") ? "savedHint" : chat.ai.provider === "ollama" ? "ollamaHint" : "aiHint"))
                    color: chat.m.secondary
                    font.pixelSize: chat.u(12)
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }
            }
            Column {
                id: messages
                width: transcript.width - chat.u(10)
                spacing: chat.u(9)
                Repeater {
                    model: chat.ai.rows
                    delegate: Item {
                        id: bubble
                        required property var modelData
                        readonly property bool own: modelData.role === "user"
                        readonly property bool status: modelData.role === "status"
                        width: messages.width
                        height: body.implicitHeight + chat.u(own ? 14 : 4)
                        Rectangle {
                            visible: bubble.own
                            anchors.right: parent.right
                            width: body.width + chat.u(22)
                            height: parent.height
                            radius: chat.u(14)
                            color: chat.api.theme.surface0
                        }
                        TextEdit {
                            id: body
                            x: bubble.own ? parent.width - width - chat.u(11) : chat.u(3)
                            y: chat.u(bubble.own ? 7 : 2)
                            width: bubble.own ? Math.min(implicitWidth, parent.width * 0.82) : parent.width - chat.u(6)
                            readOnly: true
                            selectByMouse: true
                            wrapMode: TextEdit.Wrap
                            textFormat: TextEdit.PlainText
                            text: bubble.status ? chat.m.tr("ai_" + bubble.modelData.text) : bubble.modelData.text
                            font.family: chat.api.theme.fontFamily
                            font.pixelSize: chat.u(bubble.status ? 12 : 13)
                            color: bubble.own ? chat.api.theme.text : bubble.status ? chat.m.tint : chat.m.foreground
                            selectionColor: chat.m.accent
                            selectedTextColor: chat.api.theme.crust
                        }
                    }
                }
                TextEdit {
                    id: liveReply
                    readOnly: true
                    selectByMouse: true
                    font.family: chat.api.theme.fontFamily
                    visible: chat.ai.current && !!text
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.Wrap
                    width: messages.width
                    color: chat.m.foreground
                    font.pixelSize: chat.u(13)
                }
                Row {
                    visible: chat.ai.current
                    spacing: chat.u(7)
                    PluginText {
                        text: chat.m.tr(chat.ai.cancelled ? "stopping" : "busy")
                        color: chat.m.secondary
                        font.pixelSize: chat.u(12)
                    }
                    Repeater {
                        model: 3
                        Rectangle {
                            id: dot
                            required property int index
                            anchors.verticalCenter: parent.verticalCenter
                            width: chat.u(5)
                            height: width
                            radius: width / 2
                            color: chat.m.tint
                            SequentialAnimation on opacity {
                                running: dot.visible && chat.m.motionMs > 0
                                loops: Animation.Infinite
                                PauseAnimation { duration: dot.index * 130 }
                                NumberAnimation { from: 0.3; to: 1; duration: 310 }
                                NumberAnimation { from: 1; to: 0.3; duration: 310 }
                                PauseAnimation { duration: (2 - dot.index) * 130 }
                            }
                        }
                    }
                }
            }
        }
        PluginText {
            visible: !chat.picking && !chat.choosingAccess && (chat.argvConfirmed || !!chat.issue && chat.ai.rows.length > 0 || input.length > 8000 || chat.handoff && chat.ai.rows.length > 0)
            text: chat.m.tr(chat.argvConfirmed ? "confirmArgvHint" : input.length > 8000 ? "ai_invalid" : chat.issue || "handoffHint")
            wrapMode: Text.Wrap
            color: chat.m.secondary
            font.pixelSize: chat.u(11)
            Layout.fillWidth: true
        }
        PluginText {
            Layout.fillWidth: true
            visible: !!chat.m.history && (chat.m.history.failed || chat.m.history.requested && !chat.m.history.allowed)
            text: chat.m.tr("historyError")
            wrapMode: Text.Wrap
            color: chat.m.secondary
            font.pixelSize: chat.u(11)
        }
        RowLayout {
            visible: !chat.picking && !chat.choosingAccess && chat.ai.supportsAccess && !chat.ai.busy
            Layout.fillWidth: true
            PluginButton {
                objectName: "accessButton"
                text: chat.m.tr("access_" + chat.mode)
                icon: "󰒃"
                horizontalPadding: chat.u(9)
                accentColor: chat.api.theme.surface0
                textColor: chat.mode === "full" ? chat.api.theme.red : chat.m.foreground
                onClicked: { chat.confirming = false; chat.accessStage = "settings"; }
            }
            PluginText {
                Layout.fillWidth: true
                text: chat.mode === "auto" || chat.mode === "full" ? (chat.ai.folder(chat.ai.provider) || "~/Dynamic Island/" + chat.ai.provider + "/" + chat.mode)
                      : chat.m.tr(chat.mode === "ask" ? "accessOnce" : "accessTitle")
                font.pixelSize: chat.u(11)
                color: chat.m.secondary
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideMiddle
            }
        }
        Rectangle {
            id: composer
            Layout.fillWidth: true
            visible: !chat.picking && !chat.choosingAccess
            implicitHeight: Math.max(chat.u(44), Math.min(chat.u(104), input.implicitHeight + chat.u(12)))
            color: chat.api.theme.surface0
            radius: chat.u(18)
            ScrollView {
                id: inputBox
                anchors.left: parent.left
                anchors.right: sendButton.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.margins: chat.u(6)
                anchors.leftMargin: chat.u(12)
                clip: true
                contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                TextArea {
                    id: input
                    objectName: "chatInput"
                    padding: chat.u(6)
                    leftPadding: 0
                    font.family: chat.api.theme.fontFamily
                    font.pixelSize: chat.u(13)
                    color: chat.api.theme.text
                    placeholderTextColor: chat.api.theme.subtext0
                    selectionColor: chat.m.accent
                    selectedTextColor: chat.api.theme.crust
                    background: null
                    selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.PlainText
                    placeholderText: chat.m.tr(chat.handoff ? "askAgent" : "ask")
                    Accessible.name: placeholderText
                    Component.onCompleted: text = chat.ai.draft
                    onTextChanged: {
                        chat.argvConfirmed = false;
                        if (chat.pendingText && chat.pendingText !== text) chat.dismissAccess();
                        if (activeFocus) chat.ai.saveDraft(text);
                    }
                    Keys.onPressed: event => {
                        if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) return;
                        if (event.modifiers & Qt.ShiftModifier) return;
                        if (!chat.m.option("enterSends") && !(event.modifiers & Qt.ControlModifier)) return;
                        event.accepted = true;
                        if (!chat.argvConfirmed && !event.isAutoRepeat) chat.send();
                    }
                }
            }
            IconAction {
                id: sendButton
                objectName: "chatSend"
                anchors.right: parent.right
                anchors.rightMargin: chat.u(6)
                anchors.bottom: parent.bottom
                anchors.bottomMargin: chat.u(6)
                plugin: chat.api
                primary: true
                icon: chat.ai.busy ? "󰓛" : chat.handoff ? "󰏌" : "󰁝"
                label: chat.m.tr(chat.ai.busy ? "stop" : chat.argvConfirmed ? "confirmArgv" : chat.handoff ? "sendTask" : "send")
                enabled: chat.ai.busy ? !chat.ai.cancelled : chat.ai.canSend && !!input.text.trim() && input.length <= 8000
                onClicked: if (chat.ai.busy) chat.ai.cancel(); else chat.send()
            }
        }
    }

}
