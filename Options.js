.pragma library

const pages = [
    { key: "appearance", fields: [
        { key: "language", initial: "systemLanguage", choices: ["systemLanguage", "en", "ru", "ua", "de", "es"] },
        { key: "accent", initial: "blue", swatches: ["blue", "mauve", "teal", "peach", "green", "pink"] },
        { key: "placement", initial: "topCenter", choices: ["topLeft", "topCenter", "topRight", "bottomLeft", "bottomCenter", "bottomRight"] },
        { key: "islandWidth", initial: 324, min: 280, max: 500, step: 2, unit: "px" },
        { key: "topGap", initial: 10, min: 0, max: 150, step: 2, unit: "px" },
        { key: "shape", initial: "round", choices: ["round", "theme", "soft"] },
        { key: "background", initial: "base", choices: ["base", "mantle", "crust", "surface0"] },
        { key: "motion", initial: "smooth", choices: ["off", "quick", "smooth", "relaxed"] },
        { key: "idleHandle", initial: true, hint: "idleDesc" },
        { key: "splitActivities", initial: true },
        { key: "gestures", initial: true, hint: "gestureHint" },
        { key: "idleClock", initial: true, when: "idleHandle" },
        { key: "autoCollapse", initial: true, hint: "autoCollapseHint" },
        { key: "collapseDelay", initial: 2, min: 1, max: 10, step: 1, unit: "sec", when: "autoCollapse" }
    ] },
    { key: "player", fields: [
        { key: "compactStyle", initial: "minimal", choices: ["minimal", "controls"] },
        { key: "showCover", initial: true },
        { key: "secondLine", initial: "artist", choices: ["artist", "sourceName", "both"] },
        { key: "progress", initial: true },
        { key: "spectrum", initial: true },
        { key: "barsCount", initial: 7, min: 4, max: 12, when: "spectrum" },
        { key: "seekStep", initial: 10, min: 5, max: 30, step: 5, unit: "sec" },
        { key: "pausedSec", initial: 15, min: 0, max: 120, step: 5, unit: "sec", hint: "pausedDesc" },
        { key: "lyrics", initial: false, hint: "lyricsDesc" }
    ] },
    { key: "files", fields: [
        { key: "shelfEnabled", initial: true, hint: "shelfDesc" },
        { key: "fileAction", initial: "copy", choices: ["copy", "move"], hint: "fileActionDesc", when: "shelfEnabled" },
        { key: "revealMs", initial: 180, min: 0, max: 800, step: 20, unit: "ms", when: "shelfEnabled" },
        { key: "lingerMs", initial: 300, min: 0, max: 1500, step: 50, unit: "ms", when: "shelfEnabled" },
        { key: "maxRows", initial: 4, min: 1, max: 6, when: "shelfEnabled" },
        { key: "imagePreview", initial: true, when: "shelfEnabled" },
        { key: "expiry", initial: 0, min: 0, max: 120, step: 5, unit: "minutes", when: "shelfEnabled", hint: "expiryHint" },
        { key: "showFileIcon", initial: true, when: "shelfEnabled" }
    ] },
    { key: "signals", fields: [
        { key: "headphones", initial: true, hint: "headphoneHint" },
        { key: "volumeHud", initial: false, hint: "volumeDesc" },
        { key: "capsHud", initial: true },
        { key: "notices", initial: false, hint: "noticesDesc" },
        { key: "noticePreview", initial: false, hint: "previewDesc", when: "notices" },
        { key: "downloads", initial: false, hint: "downloadDesc" },
        { key: "downloadNames", initial: false, when: "downloads" }
    ] },
    { key: "assistants", fields: [
        { key: "provider", initial: "codex", choices: ["codex","claude","opencode","antigravity","gemini","ollama"] },
        { key: "saveHistory", initial: false, hint: "saveHint" },
        { key: "aiWatch", initial: false, hint: "watchDesc" },
        { key: "aiIndicator", initial: true, hint: "indicatorDesc" },
        { key: "enterSends", initial: true, hint: "enterDesc" }
    ] }
]

const fields = {}
for (const page of pages) {
    for (const field of page.fields) fields[field.key] = field;
}

function read(plugin, key) {
    const field = fields[key];
    const value = plugin ? plugin.setting(key, field.initial) : field.initial;
    if (typeof field.initial === "boolean")
        return typeof value === "boolean" ? value : field.initial;
    if (typeof field.initial === "number")
        return Number.isFinite(value) ? Math.max(field.min, Math.min(field.max, Math.round(value))) : field.initial;
    return (field.choices || field.swatches).includes(value) ? value : field.initial;
}

function motionMs(plugin) {
    return ({off: 0, quick: 140, smooth: 245, relaxed: 380})[read(plugin, "motion")];
}
