pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.sdk
import "NativeNotes.js" as Native
import "Planner.js" as Planner

ColumnLayout {
    id: notes
    required property var m
    required property int limit
    readonly property var api: m.plugin
    readonly property var book: m.sharedNotes
    readonly property var matches: Native.filtered(book.rows, search.text)
    property bool reading: false
    opacity: noteShift.alpha
    transform: PageSlide {
        id: noteShift
        position: !notes.book.editing ? 0 : notes.reading ? 2 : 1
        ms: notes.m.motionMs
        distance: notes.u(20)
    }
    property bool confirming: false
    function u(n) { return Math.round(api.s(n)); }
    function format(mark) {
        const start = editor.selectionStart;
        const end = editor.selectionEnd;
        editor.insert(end, mark);
        editor.insert(start, mark);
        editor.forceActiveFocus();
        editor.select(start + mark.length, end + mark.length);
    }
    function sync() {
        if (editor.text !== book.note) editor.text = book.note;
        if (titleField.text !== book.title) titleField.text = book.title;
    }
    spacing: u(7)
    Component.onCompleted: sync()
    Connections {
        target: notes.book
        function onEditingChanged() {
            notes.confirming = notes.reading = false;
            notes.sync();
        }
        function onNoteChanged() { notes.sync(); }
        function onTitleChanged() { notes.sync(); }
    }
    component Field: TextField {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        implicitHeight: notes.u(33)
        leftPadding: notes.u(11)
        rightPadding: leftPadding
        selectByMouse: true
        color: notes.api.theme.text
        placeholderTextColor: notes.api.theme.subtext0
        selectionColor: notes.m.accent
        selectedTextColor: notes.api.theme.crust
        font.family: notes.api.theme.fontFamily
        font.pixelSize: notes.u(13)
        background: Rectangle { color: notes.api.theme.surface0; radius: notes.u(11) }
    }
    RowLayout {
        visible: !notes.book.editing
        Layout.fillWidth: true
        Field {
            id: search
            placeholderText: notes.api.t("notesSearch")
            onAccepted: if (notes.matches.length && !notes.book.dirty) notes.book.select(notes.matches[0])
        }
        PluginButton {
            icon: "󰐕"
            text: notes.api.t("addNote")
            horizontalPadding: notes.u(11)
            enabled: notes.book.ready && !notes.book.dirty
            accentColor: notes.m.accent
            textColor: notes.api.theme.crust
            onClicked: {
                search.clear();
                notes.book.select(null);
                titleField.forceActiveFocus();
            }
        }
    }
    PluginButton {
        Layout.fillWidth: true
        visible: !notes.book.editing && (notes.book.dirty || notes.book.legacy.length > 0)
        enabled: notes.book.ready || notes.book.dirty
        text: notes.book.dirty ? notes.api.t("notesDraft") : notes.api.t("notesImport").arg(notes.book.legacy.length)
        textColor: notes.api.theme.text
        accentColor: notes.api.theme.surface0
        onClicked: {
            if (notes.book.dirty) notes.book.editing = true;
            else notes.book.importLegacy();
        }
    }
    ListView {
        id: list
        visible: !notes.book.editing && notes.book.ready && count > 0
        Layout.fillWidth: true
        implicitHeight: Math.min(contentHeight, Math.max(notes.u(108), Math.min(notes.u(260), notes.limit - notes.u(90))))
        model: notes.matches
        spacing: notes.u(5)
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        enabled: !notes.book.dirty
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        delegate: ItemDelegate {
            id: entry
            required property var modelData
            width: list.width - (list.contentHeight > list.height ? notes.u(9) : 0)
            height: notes.u(43)
            horizontalPadding: notes.u(11)
            hoverEnabled: true
            Accessible.name: modelData.title
            onClicked: notes.book.select(modelData)
            background: Rectangle {
                radius: notes.u(11)
                color: entry.hovered || entry.activeFocus ? notes.api.theme.surface1 : notes.api.theme.surface0
            }
            contentItem: RowLayout {
                spacing: notes.u(9)
                PluginIcon {
                    text: entry.modelData.pinned ? "󰐃" : "󰈙"
                    color: entry.modelData.pinned ? notes.m.accent : notes.api.theme.subtext0
                    font.pixelSize: notes.u(17)
                }
                PluginText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: entry.modelData.title || notes.api.t("note")
                    textFormat: Text.PlainText
                    maximumLineCount: 1
                    elide: Text.ElideRight
                    font.pixelSize: notes.u(13)
                }
                PluginText {
                    visible: list.width > notes.u(250)
                    text: entry.modelData.updatedAt ? Qt.formatDateTime(new Date(entry.modelData.updatedAt), "dd.MM  hh:mm") : ""
                    color: notes.api.theme.subtext0
                    font.pixelSize: notes.u(11)
                }
                PluginIcon { text: "󰅂"; color: notes.api.theme.subtext0; font.pixelSize: notes.u(16) }
            }
        }
    }
    PluginText {
        visible: !notes.book.editing && notes.book.ready && !list.count
        Layout.fillWidth: true
        topPadding: notes.u(20)
        bottomPadding: topPadding
        horizontalAlignment: Text.AlignHCenter
        text: notes.api.t(search.text.trim() ? "notesNoMatches" : "notesEmpty")
        color: notes.m.secondary
    }
    RowLayout {
        visible: notes.book.editing
        Layout.fillWidth: true
        IconAction {
            plugin: notes.api
            label: notes.api.t("backSettings")
            icon: "󰅁"
            onClicked: notes.book.leave()
        }
        Field {
            id: titleField
            placeholderText: notes.api.t("notesTitle")
            onTextEdited: notes.book.modify("title", text)
            onAccepted: editor.forceActiveFocus()
        }
        IconAction {
            plugin: notes.api
            label: notes.api.t(notes.book.pinned ? "unpin" : "pin")
            icon: "󰐃"
            primary: notes.book.pinned
            onClicked: notes.book.modify("pinned", !notes.book.pinned)
        }
        IconAction {
            plugin: notes.api
            label: notes.api.t(notes.reading ? "edit" : "preview")
            icon: notes.reading ? "󰏫" : "󰈈"
            primary: notes.reading
            onClicked: notes.reading = !notes.reading
        }
    }
    Rectangle {
        visible: notes.book.editing
        Layout.fillWidth: true
        implicitHeight: Math.max(notes.u(105), Math.min(notes.u(218), notes.limit - notes.u(116)))
        color: notes.api.theme.surface0
        radius: notes.u(15)
        ScrollView {
            anchors.fill: parent
            anchors.margins: notes.u(9)
            visible: !notes.reading
            contentWidth: availableWidth
            clip: true
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            TextArea {
                id: editor
                placeholderText: notes.api.t("noteHint")
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                selectByMouse: true
                padding: notes.u(4)
                color: notes.api.theme.text
                font.family: notes.api.theme.fontFamily
                font.pixelSize: notes.u(14)
                placeholderTextColor: notes.api.theme.subtext0
                selectionColor: notes.m.accent
                selectedTextColor: notes.api.theme.crust
                background: null
                onTextChanged: if (activeFocus && text !== notes.book.note) notes.book.modify("note", text)
                Keys.onPressed: event => {
                    if (!(event.modifiers & Qt.ControlModifier)) return;
                    if (event.key === Qt.Key_B) notes.format("**");
                    else if (event.key === Qt.Key_I) notes.format("_");
                    else return;
                    event.accepted = true;
                }
            }
        }
        Flickable {
            visible: notes.reading
            anchors.fill: parent
            anchors.margins: notes.u(12)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentHeight: rendered.implicitHeight
            PluginText {
                id: rendered
                width: parent.width - notes.u(8)
                font.pixelSize: notes.u(14)
                textFormat: Text.StyledText
                wrapMode: Text.Wrap
                text: Planner.preview(notes.book.note)
            }
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        }
    }
    RowLayout {
        visible: notes.book.editing
        Layout.fillWidth: true
        spacing: notes.u(5)
        Repeater {
            model: ["B", "I", "•"]
            PluginButton {
                required property string modelData
                visible: !notes.reading
                Layout.preferredWidth: notes.u(32)
                text: modelData
                horizontalPadding: 0
                accentColor: notes.api.theme.surface0
                textColor: notes.api.theme.text
                onClicked: {
                    editor.forceActiveFocus();
                    if (modelData === "•") {
                        const start = editor.text.lastIndexOf("\n", editor.cursorPosition - 1) + 1;
                        editor.insert(start, "- ");
                    } else notes.format(modelData === "B" ? "**" : "_");
                }
            }
        }
        PluginText {
            Layout.fillWidth: true
            text: notes.book.issue ? "" : notes.book.dirty ? notes.api.t("saving") :
                (notes.book.original ? notes.api.t("saved") + " · " : "") + editor.length
            color: notes.m.secondary
            font.pixelSize: notes.u(11)
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
        }
        PluginButton {
            visible: !!notes.book.original && notes.book.issue !== "notesConflict"
            text: notes.api.t(notes.confirming ? "deleteYes" : "delete")
            horizontalPadding: notes.u(10)
            accentColor: notes.confirming ? notes.api.theme.red : notes.api.theme.surface0
            textColor: notes.confirming ? notes.api.theme.crust : notes.api.theme.text
            onClicked: {
                if (notes.confirming) {
                    notes.book.flush(true, false);
                    notes.confirming = false;
                } else {
                    notes.confirming = true;
                    deleteTimeout.restart();
                }
            }
            Timer { id: deleteTimeout; interval: 3500; onTriggered: notes.confirming = false }
        }
    }
    PluginText {
        Layout.fillWidth: true
        visible: !!notes.book.issue
        wrapMode: Text.Wrap
        color: notes.m.foreground
        font.pixelSize: notes.u(12)
        text: visible ? notes.api.t(notes.book.issue) : ""
    }
    RowLayout {
        Layout.fillWidth: true
        visible: !!notes.book.issue
        PluginButton {
            id: discardButton
            property bool ask: false
            visible: notes.book.editing && notes.book.dirty
            text: notes.api.t(ask ? "notesDiscardYes" : "notesDiscard")
            accentColor: ask ? notes.api.theme.red : notes.api.theme.surface0
            textColor: ask ? notes.api.theme.crust : notes.api.theme.text
            onVisibleChanged: ask = false
            onClicked: {
                if (ask) notes.book.discard();
                else { ask = true; resetAsk.restart(); }
            }
            Timer { id: resetAsk; interval: 3500; onTriggered: discardButton.ask = false }
        }
        Item { Layout.fillWidth: true }
        PluginButton {
            readonly property bool copyDraft: notes.book.issue === "notesConflict" && notes.book.dirty
            visible: notes.book.issue !== "notesBlank" && (!notes.book.dirty || notes.book.editing)
            text: notes.api.t(copyDraft ? "notesCopy" : "notesRetry")
            horizontalPadding: notes.u(9)
            accentColor: notes.m.accent
            textColor: notes.api.theme.crust
            onClicked: {
                if (notes.book.dirty) notes.book.flush(false, copyDraft);
                else { notes.book.issue = ""; notes.book.reload(); }
            }
        }
    }
}
