pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.sdk
import qs as Shell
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
    function focusInput() {
        if (book.editing) {
            reading = false;
            editor.forceActiveFocus();
        } else {
            search.forceInputFocus();
        }
    }
    function timestamp(value) {
        if (!value) return "";
        const date = new Date(value);
        if (!Number.isFinite(date.getTime())) return "";
        const locale = notes.m.dateLocale();
        return date.toLocaleDateString(locale, Locale.ShortFormat) + "  "
            + date.toLocaleTimeString(locale, Shell.DateTime.timeFormat);
    }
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
    component Field: PluginInput {
        plugin: notes.api
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        baseColor: notes.api.theme.surface0
        accentColor: notes.m.accent
        activeFocusOnTab: true
        Accessible.name: placeholderText
    }
    RowLayout {
        visible: !notes.book.editing
        Layout.fillWidth: true
        Field {
            id: search
            placeholderText: notes.m.tr("notesSearch")
            onAccepted: {
                if (!notes.matches.length || notes.book.dirty) return;
                notes.book.select(notes.matches[0]);
                notes.focusInput();
            }
        }
        PluginButton {
            icon: "󰐕"
            text: notes.m.tr("addNote")
            horizontalPadding: notes.u(11)
            enabled: notes.book.ready && !notes.book.dirty
            accentColor: notes.m.accent
            textColor: notes.api.theme.crust
            onClicked: {
                search.clear();
                notes.book.select(null);
                titleField.forceInputFocus();
            }
        }
    }
    PluginButton {
        Layout.fillWidth: true
        visible: !notes.book.editing && (notes.book.dirty || notes.book.legacy.length > 0)
        enabled: notes.book.ready || notes.book.dirty
        text: notes.book.dirty ? notes.m.tr("notesDraft") : notes.m.tr("notesImport").arg(notes.book.legacy.length)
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
                    text: entry.modelData.title || notes.m.tr("note")
                    textFormat: Text.PlainText
                    maximumLineCount: 1
                    elide: Text.ElideRight
                    font.pixelSize: notes.u(13)
                }
                PluginText {
                    visible: list.width > notes.u(250)
                    Layout.maximumWidth: list.width * 0.47
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: notes.timestamp(entry.modelData.updatedAt)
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
        text: notes.m.tr(search.text.trim() ? "notesNoMatches" : "notesEmpty")
        color: notes.m.secondary
    }
    RowLayout {
        visible: notes.book.editing
        Layout.fillWidth: true
        IconAction {
            plugin: notes.api
            label: notes.m.tr("backSettings")
            icon: "󰅁"
            onClicked: notes.book.leave()
        }
        Field {
            id: titleField
            placeholderText: notes.m.tr("notesTitle")
            onTextEdited: newText => notes.book.modify("title", newText)
            onAccepted: editor.forceActiveFocus()
        }
        IconAction {
            plugin: notes.api
            label: notes.m.tr(notes.book.pinned ? "unpin" : "pin")
            icon: "󰐃"
            primary: notes.book.pinned
            onClicked: notes.book.modify("pinned", !notes.book.pinned)
        }
        IconAction {
            plugin: notes.api
            label: notes.m.tr(notes.reading ? "edit" : "preview")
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
                placeholderText: notes.m.tr("noteHint")
                Accessible.name: placeholderText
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
            text: notes.book.issue ? "" : notes.book.dirty ? notes.m.tr("saving") :
                (notes.book.original ? notes.m.tr("saved") + " · " : "") + editor.length
            color: notes.m.secondary
            font.pixelSize: notes.u(11)
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
        }
        PluginButton {
            visible: !!notes.book.original && notes.book.issue !== "notesConflict"
            text: notes.m.tr(notes.confirming ? "deleteYes" : "delete")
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
        text: visible ? notes.m.tr(notes.book.issue) : ""
    }
    RowLayout {
        Layout.fillWidth: true
        visible: !!notes.book.issue
        PluginButton {
            id: discardButton
            property bool ask: false
            visible: notes.book.editing && notes.book.dirty
            text: notes.m.tr(ask ? "notesDiscardYes" : "notesDiscard")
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
            text: notes.m.tr(copyDraft ? "notesCopy" : "notesRetry")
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
