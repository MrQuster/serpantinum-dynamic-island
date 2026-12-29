import QtQuick
import qs as Shell

// Dispatch only registered Live Translate IPC methods, in process. A dropped
// string never becomes a shell argument or a prompt without an explicit action.
Item {
    id: bridge
    required property var host
    readonly property bool allowed: !!host.plugin && host.plugin.permissions.has("ipc") && !host.sessionLocked
    readonly property var context: allowed ? Shell.PluginManager.contextFor("mrquster.live-translate") : null
    readonly property var handler: context ? context.ipcObjects.find(o => typeof o.islandTranslate === "function") || null : null
    readonly property var engine: handler ? context.main : null
    property string input: ""
    property string issue: ""
    property int ticket: 0
    property var owner: null
    readonly property bool current: !!engine && owner === engine && ticket > 0 && engine.islandTicket === ticket
    readonly property bool busy: current && engine.status === "loading"
    readonly property string result: current ? engine.displayText(engine.translatedText) : ""
    readonly property bool done: current && engine.status === "ok"
    function clear() {
        if (current) engine.resetTranslation();
        ticket = 0;
        owner = null;
        issue = input = "";
    }
    function accept(text) {
        if (typeof text !== "string" || !text.trim() || text.length > 32000 || host.sessionLocked || !host.canOpen("translate")) return false;
        clear();
        input = text;
        host.showPage("translate");
        return true;
    }
    function translate() {
        if (!handler || busy || !input.trim()) return;
        if (current && engine.canRetry) { engine.retryTranslation(); return; }
        owner = engine;
        ticket = handler.islandTranslate(input);
        issue = ticket ? "" : "translatorBusy";
    }
    function capture() {
        if (!handler || busy) return;
        if (engine.isOpen || engine.capturing) { issue = "translatorBusy"; return; }
        host.expanded = false;
        captureDelay.restart();
    }
    Timer {
        id: captureDelay
        interval: bridge.host.motionMs + 80
        onTriggered: if (bridge.handler && !bridge.host.expanded && !bridge.engine.isOpen) bridge.handler.ocr()
    }
    function draft() {
        if (!host.canOpen("chat")) return;
        const text = done ? result : input;
        const next = (host.ai.draft ? host.ai.draft + "\n" : "") + text;
        if (next.length > 8000) { issue = "draftLong"; return; }
        host.ai.saveDraft(next);
        host.showPage("chat");
    }
    function note() {
        if (!host.canOpen("notes")) return;
        if (host.sharedNotes.dirty) { issue = "notesBusy"; return; }
        host.sharedNotes.incomingText = done ? result : input;
        host.showPage("notes");
    }
    Connections {
        target: bridge.host
        function onSessionLockedChanged() { if (bridge.host.sessionLocked) bridge.clear(); }
    }
}
