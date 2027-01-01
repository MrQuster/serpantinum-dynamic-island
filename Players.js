.pragma library

function name(player) {
    if (!player) return "";
    return String(player.identity || player.desktopEntry || String(player.dbusName || "").replace(/^org\.mpris\.MediaPlayer2\./, ""));
}

function choose(players, selected, recent, active, followShell) {
    const list = (players || []).filter(p => p && p.dbusName);
    return list.find(p => p.dbusName === selected)
        || (followShell && active && active.isPlaying && list.includes(active) ? active : null)
        || list.find(p => p.isPlaying && p.dbusName === recent)
        || list.find(p => p.isPlaying)
        || (followShell && list.includes(active) ? active : null)
        || list.find(p => p.dbusName === recent)
        || (list.includes(active) ? active : null)
        || list[0] || null;
}

function duration(seconds) {
    const n = Number(seconds);
    return Number.isFinite(n) && n > 0 ? n : 0;
}

function position(seconds, length) {
    const n = duration(seconds);
    const limit = duration(length);
    return limit > 0 ? Math.min(n, limit) : n;
}

function time(seconds) {
    const total = Math.floor(duration(seconds));
    const hours = Math.floor(total / 3600);
    const minutes = Math.floor(total / 60) % 60;
    const pad = n => n < 10 ? "0" + n : String(n);
    return (hours ? hours + ":" + pad(minutes) : minutes) + ":" + pad(total % 60);
}

// MPRIS track identity prevents a pending seek from applying to a different
// track with the same title. Firefox updates length while buffering, even
// during a drag. Keep duration out of both identity and artwork invalidation.
function trackKey(player) {
    if (!player) return "";
    const metadata = player.metadata || {};
    const raw = metadata["mpris:trackid"] || player.trackId || "";
    const trackId = String(raw.path || raw);
    return JSON.stringify([String(player.dbusName || ""), trackId,
        String(player.trackTitle || ""), String(player.trackArtist || ""),
        String(player.trackAlbum || "")]);
}

// Only positively identified media output. A bare stream title without
// music/movie/video role or artist cannot establish that it is a track.
function musicStream(nodes) {
    const candidates = [];
    for (const node of (nodes || [])) {
        if (!node || !node.properties) continue;
        const p = node.properties;
        if (p["media.class"] !== "Stream/Output/Audio") continue;
        const corked = String(p["pulse.corked"] || "").toLowerCase();
        if (corked === "true" || corked === "1") continue;
        const audio = node.audio;
        if (audio && (audio.muted === true ||
                (audio.volume !== undefined && Number.isFinite(Number(audio.volume)) && Number(audio.volume) <= 0.001))) continue;
        const role = String(p["media.role"] || "").trim().toLowerCase();
        const artist = String(p["media.artist"] || "").trim().slice(0, 512);
        if (role ? !["music","movie","video"].includes(role) : !artist) continue;
        const title = String(p["media.title"] || p["media.name"] || "").trim().slice(0, 512);
        if (!title || /^(playback|audio stream|audio|output)$/i.test(title)) continue;
        candidates.push({ title, artist, app: String(p["application.name"] || "PipeWire").trim().slice(0, 256) || "PipeWire",
            identity: String(node.id || node.name || p["object.serial"] || p["application.id"] || "") });
    }
    // PipeWire node list order can change during unrelated stream updates;
    // stable ordering avoids changing the fallback source without a playback event.
    candidates.sort((a,b) => {
        const ka = JSON.stringify([a.identity,a.app,a.artist,a.title]);
        const kb = JSON.stringify([b.identity,b.app,b.artist,b.title]);
        return ka < kb ? -1 : ka > kb ? 1 : 0;
    });
    return candidates.length ? {title:candidates[0].title, artist:candidates[0].artist, app:candidates[0].app} : null;
}
