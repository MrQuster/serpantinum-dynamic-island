.pragma library

// Store canonical file URLs only. Never interpret a drop as a command or a web URL.
function localUrl(value, restoringPin) {
    const raw = String(value || "");
    if (!/^file:\/\/(?:localhost)?\//i.test(raw) || /[\x00-\x1f\x7f?#]/.test(raw)) return "";
    const path = raw.replace(/^file:\/\/(?:localhost)?/i, "");
    try {
        const parts = path.split("/").filter(p => p !== "").map(p => decodeURIComponent(p));
        // The original shelf accepted canonical percent-encoded controls
        // such as %09 in Linux names. Keep those pins on upgrade, without
        // relaxing validation for new drops or accepting URI-list delimiters.
        const forbidden = restoringPin === true ? /[\/\r\n\x00]/ : /[\/\x00-\x1f\x7f]/;
        if (!parts.length || parts.some(p => p === "." || p === ".." || forbidden.test(p))) return "";
        const url = "file:///" + parts.map(p => encodeURIComponent(p)).join("/");
        if (restoringPin === true && /%(?:0[1-9A-F]|1[0-9A-F]|7F)/.test(url) && url !== raw) return "";
        return url;
    } catch (_) { return ""; }
}

function uniqueUrls(values, restoringPins) {
    const items = [];
    for (const value of values) {
        const url = localUrl(value, restoringPins);
        if (url && !items.includes(url)) items.push(url);
    }
    return items;
}

function displayName(url) {
    return decodeURIComponent(url.slice(url.lastIndexOf("/") + 1))
        .replace(/[\x00-\x1f\x7f]/g, c => encodeURIComponent(c));
}

function fileIcon(url) {
    const ext = displayName(url).split(".").pop().toLowerCase();
    if (["png","jpg","jpeg","gif","svg","webp","avif","heic"].includes(ext)) return "󰋩";
    if (["mp3","flac","m4a","wav","opus","ogg"].includes(ext)) return "󰎆";
    if (["mp4","mkv","webm","mov","avi"].includes(ext)) return "󰕧";
    if (["7z","zip","rar","gz","xz","tar"].includes(ext)) return "󰀼";
    if (ext === "pdf") return "󰈦";
    return "󰈔";
}

function expired(files, pins, added, now, minutes) {
    if (!(minutes > 0)) return [];
    return files.filter(url => !pins.includes(url) && Number.isFinite(added[url])
        && now - added[url] >= minutes * 60000);
}
