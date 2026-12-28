pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import "Chat.js" as Chat

Item {
    id: ai
    required property var host
    readonly property var plugin: host.plugin
    readonly property bool allowed: !!plugin && plugin.permissions.has("exec")
    readonly property bool online: !!plugin && plugin.permissions.has("network")
    readonly property bool watching: host.ready && allowed && host.option("aiWatch")
    readonly property bool opened: host.expanded && host.page === "chat" && !host.preferencesOpen
    readonly property bool active: host.ready && allowed && (watching || opened || busy)
    readonly property string provider: host.option("provider")
    readonly property string model: {
        const stored = plugin ? plugin.setting("aiModels", {}) : {};
        const value = stored && typeof stored[provider] === "string" ? stored[provider] : "";
        return Chat.modelId(provider, value);
    }
    readonly property string thread: provider + "/" + model
    readonly property var rows: threads[thread] || []
    readonly property string draft: drafts[thread] || ""
    readonly property bool busy: !!requestKey
    readonly property bool current: busy && requestThread === thread
    readonly property var activity: Chat.activity(watching ? providers : {}, requestKey)
    readonly property string primary: activity[0] || ""
    readonly property bool available: !!(providers[provider] && providers[provider].available)
    readonly property bool handoff: provider === "antigravity" && !(providers.antigravity && providers.antigravity.direct)
    readonly property bool canSend: allowed && (online || provider === "ollama") && available && !busy && !request.running
    // Kept outside appearance profiles. Only the per-client confirmation
    // writes a persistent full grant. Old/unknown values default to chat.
    readonly property bool supportsAccess: provider !== "ollama" && !handoff
    readonly property string access: supportsAccess && allowed ? storedMode(provider) : "chat"
    readonly property var accessChoices: plugin ? plugin.setting("clientGrants", {}) || {} : {}
    readonly property var folders: plugin ? plugin.setting("clientFolders", {}) || {} : {}
    function storedMode(key) {
        const entry = accessChoices[key];
        if (!entry || entry.client !== key || entry.schema !== 1) return "chat";
        return ["ask", "auto", "full"].includes(entry.mode) ? entry.mode : "chat";
    }
    function folder(key) { return typeof folders[key] === "string" ? folders[key] : ""; }
    function saveFolder(key, path) {
        if (busy || !Chat.ids.includes(key) || key === "ollama") return;
        const next = Object.assign({}, folders);
        next[key] = path.trim();
        plugin.setSetting("clientFolders", next);
    }
    function setAccess(key, mode, confirmedClient) {
        if (busy || !Chat.ids.includes(key) || key === "ollama" ||
                !["chat","ask","auto","full"].includes(mode)) return;
        if (mode === "full" && (!allowed || confirmedClient !== key)) return;
        const next = Object.assign({}, accessChoices);
        next[key] = {schema:1, client:key, mode:mode};
        plugin.setSetting("clientGrants", next);
    }
    function preferAccess(mode) { if (supportsAccess) setAccess(provider, mode, ""); }
    function resetAccess() { if (!busy) plugin.setSetting("clientGrants", {}); }
    property var providers: ({})
    property var drafts: ({})
    property var threads: ({})
    property int requestSerial: 0
    property string requestKey: ""
    property string requestThread: ""
    property string payload: ""
    property string answer: ""
    property string feedback: ""
    property string feedbackKey: ""
    property string monitorError: ""
    property bool cancelled: false
    property bool completed: false
    signal restored()
    signal scrolled()
    signal resetInput()

    function clientState(key) {
        if (requestKey === key) return "busy";
        if (!allowed) return "blocked";
        return providers[key] ? providers[key].state : "checking";
    }
    function choose(key) {
        if (Chat.ids.includes(key) && provider !== key) plugin.setSetting("provider", key);
    }
    function saveDraft(value) {
        const next = Object.assign({}, drafts);
        delete next[thread];
        next[thread] = value;
        drafts = next;
    }
    function updateRows(key, entries) {
        const next = Object.assign({}, threads);
        delete next[key];
        next[key] = entries.slice(-40);
        threads = next;
        scrolled();
    }
    function clear() {
        if (current) return;
        updateRows(thread, []);
        saveDraft("");
        resetInput();
    }
    function send(text, allowArgv, mode, confirmedFull) {
        if (mode === undefined) mode = access;
        const fullGrant = mode === "full" && (access === "full" || (access === "ask" && confirmedFull === true));
        if (!["chat", "auto", "full"].includes(mode) || (!supportsAccess && mode !== "chat")
                || (mode === "full" && !fullGrant)) return false;
        text = text.trim();
        if (!canSend || !text || text.length > 8000 || handoff && allowArgv !== true) return false;
        answer = "";
        cancelled = completed = false;
        requestSerial = requestSerial >= 2147483647 ? 1 : requestSerial + 1;
        payload = JSON.stringify({requestId: requestSerial, provider: provider, model: model, prompt: text,
            access: mode, confirmedFull: fullGrant, workspace: mode === "chat" ? "" : folder(provider),
            allowArgv: handoff && allowArgv === true, history: handoff || mode !== "chat" ? [] : Chat.history(rows)});
        requestThread = thread;
        requestKey = provider;
        saveDraft("");
        updateRows(thread, rows.concat([{role: "user", text: text}]));
        request.running = true;
        startup.restart();
        return true;
    }
    function cancel() {
        if (!busy || cancelled) return;
        cancelled = true;
        payload = "";
        if (request.running) request.signal(15);
        else finish("stopped");
    }
    function receive(line) {
        if (cancelled || !busy) return;
        let item;
        try { item = JSON.parse(line); } catch (_) { return; }
        if (!item || item.requestId !== requestSerial) return;
        if (item.event === "text" || item.event === "replace") {
            if (typeof item.text !== "string") return;
            answer = (item.event === "text" ? answer : "") + item.text;
            scrolled();
        } else if (item.event === "error") {
            finish(item.code || "failed");
        } else if (item.event === "done" || item.event === "handoff") {
            finish(item.event);
        }
    }
    function finish(code) {
        if (!busy) return;
        startup.stop();
        const wasOpen = opened && current;
        const key = requestThread;
        const entries = (threads[key] || []).slice();
        if (answer) entries.push({role: "assistant", text: answer});
        if (code !== "done") entries.push({role: "status", text: code});
        if (!wasOpen && code !== "stopped") {
            feedbackKey = requestKey;
            feedback = code === "done" || code === "handoff" ? code : "failed";
            dismiss.restart();
        }
        completed = true;
        answer = payload = requestKey = requestThread = "";
        updateRows(key, entries);
    }
    // Catalog requests outlive the picker. A late callback cannot replace the
    // choices for a different provider, or restore data after revocation.
    property string catalogProvider: ""
    property string catalogState: ""
    property var catalog: []
    property int catalogSequence: 0
    function clearModels() {
        ++catalogSequence;
        catalogDeadline.stop();
        catalogProvider = "";
        catalogState = "";
        catalog = [];
    }
    function loadModels(key) {
        if (!Chat.ids.includes(key) || busy) return;
        clearModels();
        catalogProvider = key;
        if (!allowed) { catalogState = "blocked"; return; }
        if (key === "antigravity" && !online) { catalogState = "network"; return; }
        const serial = catalogSequence;
        catalogState = "loading";
        catalogDeadline.restart();
        function finish(code, output) {
            if (serial !== catalogSequence || !allowed) return;
            ++catalogSequence;
            catalogDeadline.stop();
            let data;
            try { data = JSON.parse(output); } catch (_) { data = null; }
            if (code !== 0 || !data || !Array.isArray(data.models)) {
                catalogState = code === -1 || code === 127 ? "python" : "unavailable";
                return;
            }
            catalog = data.models.filter(row => row && typeof row.id === "string"
                && row.id && Chat.modelValid(row.id) && typeof row.label === "string" && row.label);
            catalogState = catalog.length ? data.source : data.source === "missing" ? "missing" : "unavailable";
        }
        try {
            const command = ["python3", "-B", plugin.path + "/models.py", key];
            if (plugin.exec(command, finish) === false) finish(1, "");
        } catch (_) { finish(1, ""); }
    }
    Timer {
        id: catalogDeadline
        interval: 6000
        onTriggered: {
            ++ai.catalogSequence;
            ai.catalogState = "unavailable";
        }
    }
    function checkInstalled() {
        if (!active || watching) return;
        plugin.exec(["python3", "-B", plugin.path + "/assistant.py", "list"], (code, out) => {
            if (!ai.active || ai.watching) return;
            if (code !== 0) ai.monitorError = "python";
            else ai.acceptStatus(out);
        });
    }
    function acceptStatus(line) {
        if (!allowed) return;
        try {
            const item = JSON.parse(line);
            if (item.event === "providers" && item.data) {
                providers = item.data;
                monitorError = "";
            }
        } catch (_) { monitorError = "failed"; }
    }
    onActiveChanged: {
        if (active) Qt.callLater(checkInstalled);
        else providers = {};
    }
    onWatchingChanged: {
        providers = {};
        monitorError = "";
        if (!watching) Qt.callLater(checkInstalled);
    }
    onAllowedChanged: if (!allowed) { clearModels(); cancel(); }
    onOnlineChanged: if (!online) {
        if (requestKey !== "ollama") cancel();
        if (catalogProvider === "antigravity") { clearModels(); catalogState = "network"; }
    }
    onOpenedChanged: if (opened) feedback = ""
    Connections {
        target: ai.host
        function onUnloading() { ai.clearModels(); ai.cancel(); }
    }
    Timer { id: dismiss; interval: 3600; onTriggered: ai.feedback = "" }
    Timer {
        id: startup
        interval: 3000
        onTriggered: if (!request.running && ai.busy) ai.finish("python")
    }

    // Process is needed for stdin, incremental replies and targeted cancellation.
    // The bridge takes stdin. Only the explicitly confirmed agentapi handoff uses CLI argv.
    Process {
        id: monitor
        command: ["python3", "-B", ai.plugin ? ai.plugin.path + "/assistant.py" : "", "watch"]
        running: ai.watching
        stdout: SplitParser { onRead: line => { if (ai.watching) ai.acceptStatus(line); } }
        onExited: if (ai.watching) {
            ai.monitorError = "python";
            ai.providers = {};
        }
    }
    Process {
        id: request
        command: ["python3", "-B", ai.plugin ? ai.plugin.path + "/assistant.py" : "", "chat"]
        stdinEnabled: true
        stdout: SplitParser { onRead: line => ai.receive(line) }
        onStarted: {
            if (!ai.allowed || !ai.busy || ai.cancelled) { request.signal(15); return; }
            write(ai.payload + "\n");
            ai.payload = "";
        }
        onExited: {
            if (ai.busy && !ai.completed) ai.finish(ai.cancelled ? "stopped" : "failed");
        }
    }
}
