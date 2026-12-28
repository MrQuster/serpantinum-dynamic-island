.pragma library

// Cache returns either an already-escaped local URL or a native filename.
// Encoding each native path component avoids interpreting '#', '?' or '%' as URL syntax.
function local(value) {
    const raw = String(value || "");
    if (!raw || /[\u0000\r\n]/.test(raw)) return "";
    if (raw.startsWith("file:///")) return raw;
    if (!raw.startsWith("/") || raw.startsWith("//")) return "";
    try {
        return "file://" + raw.split("/").map(s => encodeURIComponent(s)).join("/");
    } catch (_) { return ""; }
}

// Cached artwork belongs to the shell's active player. A late result for
// a different URL can have the same title/artist, even on the same bus.
function cached(cache, player, raw) {
    if (!raw || !cache || !player || !cache.artUrl) return "";
    const track = [player.dbusName, player.trackTitle || "", player.trackArtist || ""].join("\n");
    if (cache.artTrack !== track || cache.artRawUrl !== raw) return "";
    return local(cache.artUrl);
}
