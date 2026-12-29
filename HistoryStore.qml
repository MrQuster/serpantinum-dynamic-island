import QtQuick
import Quickshell.Io
import "Chat.js" as Chat

Item {
    id: store
    required property var host
    readonly property var ai: host.ai
    readonly property bool requested: host.option("saveHistory")
    readonly property bool allowed: !host.aiOff && !!host.plugin && host.plugin.permissions.has("exec")
    property bool ready: false
    property bool failed: false
    property bool preparing: false
    property bool erasePending: false
    property bool mounted: false
    readonly property string path: host.plugin ? host.plugin.dataDir + "/private/chat.json" : ""
    Component.onCompleted: { mounted = true; sync(); }
    onRequestedChanged: {
        if (!mounted || !host.ready || !host.plugin) return;
        if (!requested) erasePending = true;
        sync();
    }
    onAllowedChanged: if (mounted) sync()
    function sync() {
        ready = false;
        save.stop();
        disk.path = "";
        if (preparing || !allowed || (!requested && !erasePending)) return;
        const deleting = erasePending;
        preparing = true;
        failed = false;
        host.plugin.exec(["python3", "-I", "-B", host.plugin.path + "/storage.py",
                          deleting ? "erase" : "prepare", host.plugin.dataDir], code => {
            preparing = false;
            if (code !== 0) { failed = true; return; }
            if (deleting) erasePending = false;
            if (deleting || !requested || !allowed || erasePending) { sync(); return; }
            disk.path = path;
        });
    }
    FileView {
        id: disk
        atomicWrites: true
        blockWrites: true
        printErrors: false
        onLoadFailed: if (path) store.failed = true
        onSaveFailed: store.failed = true
        onSaved: store.failed = false
        onLoaded: {
            if (!path || store.ready || !store.allowed || !store.requested) return;
            let restored;
            try { restored = Chat.snapshot(JSON.parse(text()),store.ai.clients); }
            catch (_) { store.failed = true; return; }
            store.ai.threads = Object.assign({}, restored.threads, store.ai.threads);
            store.ai.drafts = Object.assign({}, restored.drafts, store.ai.drafts);
            store.ai.restored();
            store.ready = true;
            save.restart();
        }
    }
    function flush() {
        if (!ready || !requested || !allowed || !disk.path) return;
        const data = Chat.snapshot({threads: ai.threads, drafts: ai.drafts},ai.clients);
        disk.setText(JSON.stringify(data));
    }
    Timer { id: save; interval: 500; onTriggered: store.flush() }
    Connections {
        target: store.ai
        function onThreadsChanged() { if (store.ready) save.restart(); }
        function onDraftsChanged() { if (store.ready) save.restart(); }
    }
    Connections {
        target: store.host
        function onUnloading() { if (save.running) store.flush(); }
    }
}
