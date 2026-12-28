.pragma library

// Do not read a summary or retain a native notification unless preview was explicitly enabled.
function present(row, preview) {
    if (!row || !row.appName || !row.notif || row.notif.lastGeneration || row.notif.tracked !== true) return null;
    return {
        label: String(row.appName) + (preview && row.summary ? " · " + String(row.summary) : ""),
        item: preview ? row.notif : null
    };
}
