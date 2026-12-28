.pragma library

function dateKey(value) {
    const pad = n => String(n).padStart(2, "0");
    return value.getFullYear() + "-" + pad(value.getMonth() + 1) + "-" + pad(value.getDate());
}

function days(year, month) {
    const first = new Date(year, month, 1, 12);
    const offset = (first.getDay() + 6) % 7;
    return Array.from({length: 42}, (_, i) => {
        const day = new Date(year, month, i - offset + 1, 12);
        return {date: day, key: dateKey(day), number: day.getDate(), inside: day.getMonth() === month};
    });
}

function preview(text) {
    // Render a tiny subset of Markdown. No external images or HTML.
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
        .replace(/^[-*] /gm, "• ").replace(/\*\*([^*\n]+)\*\*/g, "<b>$1</b>")
        .replace(/_([^_\n]+)_/g, "<i>$1</i>").replace(/\n/g, "<br>");
}

function eventsFor(rows, date) {
    return rows.filter(row => row.day === date).sort((a,b) => a.time.localeCompare(b.time));
}

function sanitizeEvents(raw) {
    if (!Array.isArray(raw)) return [];
    const rows = raw.filter(row => row && typeof row.title === "string" &&
        typeof row.day === "string" && typeof row.time === "string" && typeof row.id === "string");
    // Preserve all legacy events even when old Date.now() IDs collide.
    const reserved = new Set(rows.map(row => row.id));
    const used = new Set();
    return rows.map(row => {
        let id = row.id;
        if (used.has(id)) {
            let suffix = 1;
            do { id = row.id + "-legacy-" + suffix++; } while (used.has(id) || reserved.has(id));
        }
        used.add(id);
        return Object.assign({}, row, {id: id});
    });
}
