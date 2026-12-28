import QtQuick
import Quickshell.Io
import qs as Shell
import "NativeNotes.js" as Native

Item {
    id: store
    required property var host
    readonly property bool opened: host.expanded && host.page === "notes" && !host.preferencesOpen && !host.sessionLocked
    property var rows: []
    property bool ready: false
    property bool writing: false
    property bool saved: false
    property bool initializing: false
    property bool missing: false
    property bool editing: false
    property var original: null
    property string incomingText: ""
    property string title: ""
    property string note: ""
    property bool pinned: false
    property bool dirty: false
    property string issue: ""
    property bool imported: false
    readonly property var legacy: imported ? [] : host.notebook.pages.filter(text => text.trim())
    readonly property bool hasContent: !!(title.trim() || note.trim())

    // Do not read the native store until the user opens Notes. The calendar and
    // legacy plugin settings never receive the contents of the shared notebook.
    onOpenedChanged: {
        if (opened) {
            imported = !!host.plugin.setting("nativeNotesImported", false);
            file.path = Shell.Caching.getStateDir("quickactions") + "/notes.json";
        } else {
            if (dirty) flush();
            persist.stop();
            editing = false;
            if (!dirty) reset(null);
            incomingText = "";
            file.path = "";
            rows = [];
            ready = false;
        }
    }
    Connections {
        target: store.host
        function onUnloading() { if (store.dirty && store.opened) store.flush(); }
    }
    Timer { id: persist; interval: 650; onTriggered: store.flush() }
    FileView {
        id: file
        printErrors: false
        atomicWrites: true
        watchChanges: store.opened
        onFileChanged: if (store.opened && !store.writing) reload()
        onLoaded: if (path && !store.writing) {
            store.missing = false;
            store.receive(Native.parse(text()));
        }
        onLoadFailed: error => {
            if (!path || store.writing) return;
            store.missing = error === FileViewError.FileNotFound;
            store.receive(store.missing ? [] : null);
        }
        onSaved: store.saved = true
        onSaveFailed: store.saved = false
    }
    // Native FileView preserves modes but creates files with the session umask.
    // Initialize a new store privately when the command permission is available.
    // No note titles or content are ever passed to a process.
    function prepare(importing) {
        if (!missing) return false;
        if (!host.plugin.permissions.has("exec")) {
            issue = "notesInit";
            return true;
        }
        if (initializing) return true;
        initializing = true;
        host.plugin.exec(["python3", "-I", "-B", host.plugin.path + "/init_notes.py",
                          Shell.Caching.getStateDir("quickactions")], code => {
            initializing = false;
            if (!opened) return;
            reload();
            if (missing || code !== 0) { issue = "notesWriteError"; return; }
            if (importing) importLegacy();
            else if (dirty) persist.restart();
        });
        return true;
    }
    function reload() {
        if (!file.path) return;
        file.reload();
        file.waitForJob();
    }
    function receive(next) {
        const hadSnapshot = ready;
        ready = next !== null;
        if (!ready) { issue = "notesReadError"; return; }
        if (issue === "notesReadError" || (issue === "notesInit" && !missing)) issue = "";
        // A second output may still hold the preceding snapshot. Only propagate
        // a confirmed native save to panels with that exact previous version.
        if (hadSnapshot && !Native.sameList(rows, next)) {
            const views = panels();
            if (views.some(view => Native.sameList(view.notesList, next))) {
                for (const view of views)
                    if (Native.sameList(view.notesList, rows)) view.notesList = next.slice();
            }
        }
        rows = next;
        if (incomingText && !dirty) {
            const text = incomingText;
            incomingText = "";
            select(null);
            modify("title", text.trim().split("\n")[0].slice(0, 60));
            modify("note", text);
            return;
        }
        if (!original) return;
        const fresh = rows.find(row => row.id === original.id);
        if (Native.same(fresh, original)) return;
        if (dirty) { issue = "notesConflict"; persist.stop(); return; }
        reset(fresh || null);
        if (!fresh) editing = false;
    }
    function reset(row) {
        persist.stop();
        dirty = false;
        issue = "";
        original = row;
        title = row ? row.title : "";
        note = row ? row.content : "";
        pinned = !!(row && row.pinned);
    }
    function select(row) {
        if (dirty) return;
        reset(row);
        editing = true;
        if (!row) prepare(false);
    }
    function modify(key, value) {
        if (!editing || store[key] === value) return;
        store[key] = value;
        dirty = true;
        if (issue !== "notesConflict") persist.restart();
    }
    function leave() {
        if (dirty && !flush()) return;
        reset(null);
        editing = false;
    }
    function discard() {
        reset(null);
        editing = false;
    }
    function panels() { return Native.panels(Shell.FloatingController.instances); }
    function commit(next) {
        if (!next) { issue = "notesConflict"; return false; }
        const views = panels();
        // A native save updates its in-memory list before the async disk write.
        // Do not race that pending write or overwrite a newer cache.
        for (const view of views) {
            if (!Native.sameList(view.notesList, rows)) {
                issue = "notesBusy";
                return false;
            }
        }
        writing = true;
        saved = false;
        file.setText(JSON.stringify(next));
        file.waitForJob();
        writing = false;
        if (!saved) { issue = "notesWriteError"; return false; }
        rows = next;
        for (const view of views) {
            view.notesList = next.slice();
            if (view.selectedCount && Object.keys(view.selectedIds).some(id => !next.some(row => row.id === id)))
                view.clearSelection();
        }
        issue = "";
        return true;
    }
    function flush(remove, copy) {
        persist.stop();
        if (!dirty && !remove) return true;
        if (!remove && !hasContent) {
            if (!original) { dirty = false; return true; }
            issue = "notesBlank";
            return false;
        }
        const before = copy ? null : original;
        reload();
        if (!ready || !file.path) return false;
        if (missing && !before && prepare(false)) return false;
        if (!remove && before && before.title === title.trim() && before.content === note && !!before.pinned === pinned
                && Native.same(rows.find(row => row.id === before.id), before)) {
            dirty = false;
            issue = "";
            return true;
        }
        if (before && panels().some(view => view.isEditing && view.editingNoteId === before.id)) {
            issue = "notesBusy";
            return false;
        }
        const draft = remove ? null : {title: title.trim() || host.tr("note"), content: note, pinned: pinned};
        const next = Native.change(rows, before, draft, Date.now());
        if (!commit(next)) return false;
        dirty = false;
        if (remove) discard();
        else original = before ? next.find(row => row.id === before.id) : next[0];
        return true;
    }
    function importLegacy() {
        reload();
        if (!ready || !file.path || !legacy.length || dirty || prepare(true)) return;
        let next = rows;
        for (const text of legacy.slice().reverse()) {
            if (next.some(row => row.content === text)) continue;
            const draft = {title: host.tr("note") + " " + (legacy.indexOf(text) + 1), content: text, pinned: false};
            next = Native.change(next, null, draft, Date.now());
        }
        if (next !== rows && !commit(next)) return;
        imported = true;
        host.plugin.setSetting("nativeNotesImported", true);
    }
}
