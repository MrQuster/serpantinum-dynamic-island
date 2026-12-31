.pragma library

// IDs stay strings: the core uses SQLite i64 and sends them as decimal strings.
function idOf(value) {
    if (typeof value==="number" && !Number.isSafeInteger(value)) return "";
    if (typeof value!=="number" && typeof value!=="string") return "";
    const id=String(value);
    return /^[1-9][0-9]{0,18}$/.test(id) && (id.length<19 || id<="9223372036854775807") ? id : "";
}

function safe(item) {
    return !!item && !item.sensitive && !item.isSensitive && !item.private && !item.isPrivate &&
        !item.secret && !item.password && !item.hidden && !!idOf(item.id) &&
        (item.type==="image" || item.type==="text") && typeof item.content==="string" && item.content.length>0;
}

// Only load thumbnails produced by the shell. A copied filename or URL
// must not cause an arbitrary local file read or network request.
function thumbnail(item, cache) {
    if (!safe(item) || item.type!=="image" || !cache.startsWith("/") || cache.startsWith("//")) return "";
    const prefix=cache.replace(/\/+$/,"") + "/" + item.id + "-";
    if (!item.content.startsWith(prefix) ||
        !/^[a-f0-9]{12}\.(png|jpe?g|gif|webp|bmp|tiff?)$/i.test(item.content.slice(prefix.length))) return "";
    return "file://" + item.content.split("/").map(encodeURIComponent).join("/");
}

function rank(q,text) {
    if (!q) return 0;
    const value=text.toLowerCase();
    if (value===q) return 0;
    if (value.startsWith(q)) return 1;
    if (value.includes(q)) return 2;
    let at=0;
    for (let i=0;i<value.length && at<q.length;++i) if (value[i]===q[at]) ++at;
    return at===q.length ? 3 : -1;
}

function filter(items,query,imageLabel) {
    const q=query.trim().toLowerCase();
    const groups=Array.from({length:8},()=>[]);
    for (const item of items) {
        const score=rank(q,item.type==="image" ? imageLabel : item.content);
        if (score>=0) groups[score+(item.pinned ? 0 : 4)].push(item);
    }
    return [].concat(...groups);
}

function command(op,id,cache) {
    if (!["copy","pin","delete","wipe"].includes(op)) return [];
    const args=["serpantinum-core","clipboard",op];
    if (op!=="wipe") {
        if (!idOf(id)) return [];
        args.push(String(id));
    }
    if (op!=="copy" && cache) args.push("--cache-dir",cache);
    return args;
}
