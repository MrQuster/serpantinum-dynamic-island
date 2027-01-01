.pragma library

const tabs = ["player","chat","timer","translate","notes","calendar","phone","notice","tasks","clipboard","control"]
const parts = ["clock","date","music","visualizer","agent","timer","charge","files"]
const icons = {control:"󰒕",clipboard:"󰅍",tasks:"󰄬",player:"󰎆",chat:"󰚩",timer:"󰔟",translate:"󰗊",notes:"󰏫",calendar:"󰃭",phone:"󰏲",notice:"󰂚",
    clock:"󰥔",date:"󰃭",music:"󰎆",visualizer:"󰝚",agent:"󰚩",charge:"󰋋",files:"󰈔",shortcuts:"󰌷"}
const actions = ["default","none","open","chat","timer","translate","notes","calendar","phone","clipboard","control","playPause","next","previous","settings","shelf"]
const ranges = {
    compactWidth:[180,720,360],compactHeight:[34,96,48],panelWidth:[396,900,470],panelHeight:[180,1000,520],
    compactPadding:[4,24,9],panelPadding:[6,28,14],
    radius:[0,50,24],opacity:[0,100,100],frost:[0,100,0],spacing:[0,22,7],fontSize:[10,22,13],iconSize:[11,25,15],
    speed:[0,650,245],bounce:[0,100,20],smoothness:[0,100,64],
    leftX:[0,16000,18],leftY:[0,16000,10],rightX:[0,16000,18],rightY:[0,16000,10]
}
const enums = {labels:["smart","iconOnly","always"],home:["default"].concat(tabs.filter(k=>k!=="notice")),
    click:actions,doubleClick:actions,rightClick:actions,middleClick:actions,
    wheel:["volume","tracks","none"],sideways:["tracks","volume","none"],
    anchor:["follow","topLeft","topCenter","topRight","bottomLeft","bottomCenter","bottomRight"]}
const flags = {designed:false,customSize:false,customMotion:false,customCorners:false,trackFlip:true,animatePods:true}
const colors = ["bg","fg","highlight","button"]
const modes = ["auto","always","off"]
// Each draft property belongs to exactly one reset scope. The profile
// button restores the whole layout but never deletes the saved presets.
const sections = ["arrange","tabs","paint","display","behavior","profiles","shortcuts","clients"]
const controls = {
    arrange: ["designed"],
    tabs: ["home","labels"],
    paint: ["bg","fg","highlight","button","opacity","frost","customCorners","radius","fontSize","iconSize","spacing"],
    display: ["anchor","customSize","compactPadding","panelPadding","compactWidth","compactHeight","panelWidth","panelHeight","leftX","leftY","rightX","rightY"],
    behavior: ["click","doubleClick","rightClick","middleClick","wheel","sideways","customMotion","speed","smoothness","bounce","trackFlip","animatePods"]
}
function resetLayout(data, section) {
    const defaults = clean({});
    if (section === "profiles") return defaults;
    const result = clean(data);
    if (!Object.prototype.hasOwnProperty.call(controls, section)) return result;
    for (const key of controls[section]) result[key] = defaults[key];
    if (section === "arrange") result.parts = defaults.parts;
    if (section === "tabs") result.tabs = defaults.tabs;
    return result;
}
function resetLocal(plugin, section) {
    if (section === "clients") {
        plugin.setSetting("clientGrants", {});
        plugin.setSetting("clientFolders", {});
    } else if (section === "shortcuts") {
        plugin.setSetting("localLaunchers", []);
    }
}
const groups = ["center","leftPod","rightPod"]
// Share the timing curve between the preview and the live window.
function timing(d) {
    return d.customMotion ? [0.28,0.36,0.55*(1-d.smoothness/100),1+d.bounce*0.004,1,1]
                          : [0.28,0.36,0.18,1,1,1];
}
function clamp(n,lo,hi) { return Math.max(lo, Math.min(hi,Math.round(n))); }
function text(t,limit) { return typeof t==="string" ? t.replace(/[\x00-\x1f\x7f]/g,"").slice(0,limit) : ""; }
function valid(o) {return o && typeof o === "object" && !Array.isArray(o);}
function entries(source,keys,widget) {
    const rows = [],seen=[];
    function add(e) {
        if (!valid(e) || !keys.includes(e.key) || seen.includes(e.key)) return;
        seen.push(e.key);
        const def = widget && e.key==="date" ? "off" : "auto";
        const row={key:e.key,mode:modes.includes(e.mode)?e.mode:def};
        if (widget) row.group=groups.includes(e.group)?e.group:
            (e.key==="agent"?"leftPod":["timer","charge"].includes(e.key)?"rightPod":"center");
        else {row.name=text(e.name,26);row.icon=text(e.icon,6);}
        rows.push(row);
    }
    if (Array.isArray(source)) source.slice(0,64).forEach(add);
    keys.forEach(key=>add({key:key}));
    return rows;
}
function clean(data) {
    const d=valid(data)?data:{}, result={};
    for(const key of Object.keys(ranges)){
        const r=ranges[key];
        result[key]=Number.isFinite(d[key])?clamp(d[key],r[0],r[1]):r[2];
    }
    for(const key of Object.keys(enums)) result[key]=enums[key].includes(d[key])?d[key]:enums[key][0];
    for(const key of Object.keys(flags)) result[key]=typeof d[key]==="boolean"?d[key]:flags[key];
    for(const key of colors) result[key]=typeof d[key]==="string" && /^#[0-9a-f]{6}$/i.test(d[key])?d[key]:"";
    result.tabs=entries(d.tabs,tabs,false);
    result.parts=entries(d.parts,parts,true);
    return result;
}
// Store only deliberate display differences. A saved row must not pin
// unrelated fields (e.g. a local icon must still inherit the global mode).
function screenPatch(base, layout) {
    const shared=clean(base), local=clean(layout), patch={};
    for (const key of Object.keys(shared)) {
        if (key==="tabs" || key==="parts") continue;
        if (local[key]!==shared[key]) patch[key]=local[key];
    }
    for (const list of ["tabs","parts"]) {
        const changes=[];
        const order=local[list].map(row=>row.key);
        if (order.some((key,i)=>shared[list][i].key!==key)) patch[list+"Order"]=order;
        for (const row of local[list]) {
            const old=shared[list].find(r=>r.key===row.key);
            const fields=Object.keys(row).filter(k=>old[k]!==row[k]);
            if (!fields.length) continue;
            const changed={key:row.key};
            for (const k of fields) changed[k]=row[k];
            changes.push(changed);
        }
        if (changes.length) patch[list]=changes;
    }
    return Object.keys(patch).length ? Object.assign({overrideVersion:1},patch) : null;
}
function screenDesign(base, saved) {
    const shared=clean(base);
    if (!valid(saved)) return shared;
    // Older versions copied even untouched factory rows into every profile.
    // Recover their non-default edits, including order, by stable key.
    let patch=saved;
    if (saved.overrideVersion!==1) {
        patch=screenPatch({},saved) || {};
        for (const key of ["opacity","frost"])
            if (Number.isFinite(saved[key])) patch[key]=saved[key];
    }
    const merged=Object.assign({},shared,patch);
    for (const list of ["tabs","parts"]) {
        const edits=Array.isArray(patch[list]) ? patch[list] : [];
        const order=patch[list+"Order"];
        const rows=shared[list].map(r=>Object.assign({},r,edits.find(e=>valid(e) && e.key===r.key)));
        if (Array.isArray(order)) {
            const rank=k=>order.includes(k) ? order.indexOf(k) : order.length;
            rows.sort((a,b)=>rank(a.key)-rank(b.key));
        }
        merged[list]=rows;
    }
    return clean(merged);
}
// The saved profile stays manual. The shell can change opacity at any time,
// including while the settings or the layout preview are open.
function appearance(raw, followColors, autoOpacity, shellOpacity) {
    if (!followColors && !autoOpacity) return raw;
    const result = Object.assign({}, raw);
    if (followColors) Object.assign(result, {fg:"", bg:"", button:"", highlight:""});
    if (autoOpacity) {
        result.opacity = Number.isFinite(shellOpacity) ? Math.max(0, Math.min(1, shellOpacity)) * 100 : 100;
        // A wallpaper behind the fill would mask the windows underneath.
        result.frost = 0;
    }
    return result;
}
function pack(data) {return JSON.stringify({format:"dynamic-island-style",version:1,layout:clean(data)},null,2);}
function unpack(raw) {
    if(typeof raw!=="string"||raw.length>65536) return null;
    try {
        const obj=JSON.parse(raw);
        if(obj.format==="dynamic-island-style" && obj.version===1 && valid(obj.layout)) return clean(obj.layout);
    } catch(_) {}
    return null;
}
function preset(name) {
    if(name==="serpantinum") return clean({});
    const d=clean({designed:true,customSize:true,customMotion:true,customCorners:true});
    if(name==="minimal"){
        d.compactWidth=226; d.compactHeight=36;d.labels="iconOnly";d.radius=14;d.speed=150;d.bounce=0;
        for(const p of d.parts) if(!["music","clock","files"].includes(p.key)) p.mode="off";
    } else if(name==="apple"){
        Object.assign(d,{bg:"#060608",fg:"#ffffff",highlight:"#9bc8ff",button:"#242529",radius:42,speed:370,bounce:58,compactWidth:320,opacity:94,frost:36});
    } else if(name==="gaming"){
        Object.assign(d,{bg:"#101419",fg:"#eafff4",highlight:"#6ceac4",button:"#243537",radius:12,compactWidth:310,speed:165});
        d.labels="iconOnly"; d.bounce=0;
    }
    return d;
}
function move(rows,from,to) {
    const next=rows.slice();
    if(from>=0 && to>=0 && from<rows.length && to<rows.length && from!==to) next.splice(to,0,next.splice(from,1)[0]);
    return next;
}
function visibleTab(t,playing,files,notice,active,live) {
    if (t.mode==="off") return false;
    if (t.mode==="always") return true;
    if (t.key==="tasks") return !!live || active==="tasks";
    if (t.key==="notice") return !!notice || active==="notice";
    if (t.key==="player") return !!playing;
    return t.key!=="phone" || files || active==="phone";
}
function availableTabs(d,state,active) {
    return d.tabs.filter(t=>(t.key!=="chat" || !state.aiOff) &&
        (t.key!=="tasks" || state.activities!==false) &&
        (t.key!=="clipboard" || (state.clipboard && (t.mode==="always" || state.clipboardAccess || active==="clipboard"))) &&
        visibleTab(t,state.playing,state.files,state.notice,active,state.live));
}
function landing(d,rows,playing) {
    const keys=rows.map(t=>t.key);
    if(keys.includes(d.home)) return d.home;
    if(playing && keys.includes("player")) return "player";
    return keys.includes("chat")?"chat":keys[0]||"settings";
}
function tabLabel(d,selected,files,wide) {
    return d.labels==="always" || (d.labels==="smart" && selected && !files && wide);
}
function links(list) {
    return Array.isArray(list)?list.slice(0,12).filter(x=>valid(x)&&["web","app","command"].includes(x.kind)
        && typeof x.target==="string" && x.target.trim() && x.target.length<=2048 && text(x.name,26).trim())
        .map(x=>({key:"shortcut",name:text(x.name,26),icon:text(x.icon,6)||icons.shortcuts,kind:x.kind,target:x.target.trim()})):[];
}
function argv(link) {
    if(!link || !link.target) return [];
    const t=link.target;
    if(link.kind==="web") return /^https?:\/\/[^\s]+$/i.test(t)?["xdg-open",t]:[];
    if(link.kind==="app") return /^[a-zA-Z0-9_./+-]+$/.test(t)?[t]:[];
    if(link.kind==="command"){
        try {
            const args=JSON.parse(t);
            if(Array.isArray(args)&&args.length>0&&args.length<=64&&args.every(v=>typeof v==="string"&&!v.includes("\0"))&&args[0]) return args;
        } catch(_) {}
    }
    return [];
}
