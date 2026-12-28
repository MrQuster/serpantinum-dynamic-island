.pragma library

const ids = ["codex", "claude", "opencode", "antigravity", "gemini", "ollama"]
const names = {
    codex: "ChatGPT · Codex", claude: "Claude Code", opencode: "OpenCode",
    antigravity: "Antigravity", gemini: "Gemini CLI", ollama: "Ollama"
}
const shortNames = {
    codex: "ChatGPT", claude: "Claude", opencode: "OpenCode",
    antigravity: "Antigravity", gemini: "Gemini", ollama: "Ollama"
}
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
        for (const key of ids) {
            if (key !== requestKey && providers[key] && providers[key].state === state)
                result.push(key);
        }
    }
    return result;
}
