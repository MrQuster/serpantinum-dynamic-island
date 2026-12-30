.pragma library

// Legacy history may be loaded before the first discovery cycle.
const legacyThreads = ["codex","claude","opencode","antigravity","gemini","ollama","aider"]
function isApi(key) { return /^api_[a-f0-9]{32}$/.test(key); }
function clientId(key) { return /^[a-z][a-z0-9_-]{0,47}$/.test(key) && key !== "constructor"; }
// A legacy manually typed display name is not a CLI model id.
function modelId(provider, model) {
    if (!modelValid(model)) return "";
    if (provider !== "antigravity") return model;
    if (model.toLowerCase() === "helium") return "gemini-helium-high";
    return model;
}

function modelValid(model) {
    return !model || /^[A-Za-z0-9][A-Za-z0-9_.:+/@#-]{0,127}$/.test(model);
}

function history(rows) {
    // A cancelled or failed draft must not be sent again with the next question.
    const turns = [];
    for (let i = 0; i + 1 < rows.length; ++i) {
        if (rows[i].role === "user" && rows[i + 1].role === "assistant"
                && (!rows[i + 2] || rows[i + 2].role !== "status"))
            turns.push(rows[i], rows[i + 1]);
    }
    // Limit the wire payload *before* JSON serialization. A few 64k emoji
    // replies previously exceeded the Python bridge's bounded stdin read.
    const out = [];
    let remaining = 16000;
    for (let i = turns.length - 2; i >= Math.max(0, turns.length - 12); i -= 2) {
        const question = turns[i].text;
        const room = remaining - question.length - 24;
        if (room < 2) break;
        const original = turns[i + 1].text;
        let answer = original;
        if (original.length > room) {
            // A shortened old reply is marked and cannot start on half a pair.
            const offset = original.length - room + 1;
            const low = original.charCodeAt(offset);
            answer = "…" + original.slice(offset + (low >= 0xdc00 && low <= 0xdfff ? 1 : 0));
        }
        out.unshift({role:"user",text:question}, {role:"assistant",text:answer});
        remaining = room - answer.length;
    }
    return out;
}

function activity(providers, requestKey) {
    const result = requestKey ? [requestKey] : [];
    for (const state of ["busy", "recent"]) {
        for (const key of Object.keys(providers)) {
            if (key !== requestKey && providers[key] && providers[key].installed !== false && (providers[key].activity || providers[key].state) === state)
                result.push(key);
        }
    }
    return result;
}

// Only completed turns and explicit drafts can be restored. Keep a bounded
// set of recent model conversations and never treat file contents as commands.
function snapshot(data, registered) {
    const threads = {}, drafts = {};
    let budget = 900000;
    function valid(key) {
        const slash = key.indexOf("/");
        const client = key.slice(0,slash);
        return slash > 0 && (legacyThreads.includes(client) || isApi(client) ||
            (registered && registered.includes(client))) && modelValid(key.slice(slash+1));
    }
    if (!data || typeof data !== "object" || Array.isArray(data)) throw Error("history");
    for (const key of Object.keys(data.drafts || {}).filter(valid).slice(-16)) {
        const value = data.drafts[key];
        if (typeof value === "string" && value && value.length <= 8000) drafts[key] = value;
    }
    for (const key of Object.keys(data.threads || {}).filter(valid).slice(-16).reverse()) {
        const rows = data.threads[key];
        if (!Array.isArray(rows)) continue;
        const turns = [];
        for (let n = rows.length - 2; n >= Math.max(0, rows.length - 40); --n) {
            const q = rows[n], a = rows[n + 1];
            if (!q || !a || q.role !== "user" || a.role !== "assistant" ||
                    (rows[n + 2] && rows[n + 2].role === "status") ||
                    typeof q.text !== "string" || typeof a.text !== "string" ||
                    q.text.length > 8000 || a.text.length > 128000) continue;
            if (q.text.length + a.text.length > budget) break;
            budget -= q.text.length + a.text.length;
            turns.unshift({role: "user", text: q.text}, {role: "assistant", text: a.text});
        }
        if (turns.length) threads[key] = turns;
    }
    const ordered = {};
    for (const key of Object.keys(threads).reverse()) ordered[key] = threads[key];
    return {threads: ordered, drafts: drafts};
}
