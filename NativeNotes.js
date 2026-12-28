.pragma library

// Quick Actions owns the format. Never turn an unreadable store into an empty one.
function parse(raw) {
    try {
        const list = JSON.parse(raw);
        const ids = new Set();
        if (!Array.isArray(list)) return null;
        for (const row of list) {
            if (!row || typeof row.id !== "string" || !row.id.trim() || ids.has(row.id)
                    || typeof row.title !== "string" || typeof row.content !== "string") return null;
            ids.add(row.id);
        }
        return list;
    } catch (_) { return null; }
}

function filtered(rows, query) {
    const needle = query.trim().toLowerCase();
    const matches = rows.filter(row => row.title.toLowerCase().includes(needle));
    return matches.filter(row => row.pinned).concat(matches.filter(row => !row.pinned));
}

function same(a, b) {
    return !!a && !!b && a.id === b.id && a.title === b.title
        && a.content === b.content && !!a.pinned === !!b.pinned;
}

function change(rows, original, draft, now) {
    const next = rows.slice();
    const index = original ? rows.findIndex(row => row.id === original.id) : -1;
    if (original && !same(rows[index], original)) return null;
    if (!draft) {
        if (!original) return null;
        next.splice(index, 1);
    } else {
        const fields = { title: draft.title, content: draft.content, pinned: !!draft.pinned, updatedAt: now };
        if (original) next[index] = Object.assign({}, rows[index], fields);
        else {
            let stamp = now;
            while (rows.some(row => row.id === "note_" + stamp)) ++stamp;
            next.unshift(Object.assign({ id: "note_" + stamp, createdAt: now }, fields));
        }
    }
    return next;
}

// In 2.8 Quick Actions keeps the native editor alive even on a different tab.
// Prefer the active item. Only inspect its sibling loaders for a warm Notes tab.
function panels(instances) {
    const result = [];
    function add(item) {
        if (item && item.stateLoaded && Array.isArray(item.notesList)
                && typeof item.saveNotes === "function" && !result.includes(item)) result.push(item);
    }
    for (const panel of instances || []) {
        if (!panel || typeof panel.activeModuleItem !== "function") continue;
        const active = panel.activeModuleItem();
        const tab = panel.tabModules && panel.tabModules[panel.activeIndex];
        if (tab && tab.id === "notes" && tab.tabId === undefined && active
                && active.parent && active.parent.isPluginTab === false) add(active);
        const group = active && active.parent && active.parent.parent;
        if (!group) continue;
        for (const loader of group.children) {
            if (loader.isPluginTab === false && String(loader.source || "").endsWith("/actions/Notes.qml"))
                add(loader.item);
        }
    }
    return result;
}

function sameList(a, b) {
    return a.length === b.length && a.every((row, i) => same(row, b[i]));
}
