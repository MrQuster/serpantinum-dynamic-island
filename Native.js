.pragma library

function placement(side) {
    return ({left:"topLeft",right:"topRight",bottom:"bottomCenter"})[side] || "topCenter";
}

function commands(input, enabled, running) {
    const q=String(input||"").trim().toLowerCase().replace(/\s+/g," ");
    const timer=/^timer ([1-9]\d{0,2})$/.exec(q);
    if (timer) {
        const minutes=Number(timer[1]);
        return minutes<=180 && !running && enabled("timer") ? [{id:"timer",minutes}] : [];
    }
    return ["chat","timer","notes","clipboard","tasks","control","calendar","translate","phone","player","settings","studio"]
        .filter(id=>id.startsWith(q) && enabled(id)).map(id=>({id,minutes:0}));
}

function arriving(before,devices) {
    const previous=before.slice();
    for (const device of devices) {
        const i=previous.indexOf(device.name);
        if (i<0) return device;
        previous.splice(i,1);
    }
    return null;
}

function priority(urgent,headset,notice,preferred,task) {
    if (urgent) return "timer";
    if (headset) return "headphones";
    if (task && preferred==="tasks") return "tasks";
    return notice ? "notice" : task ? "tasks" : "";
}

// Only explicitly labelled screen sources. Never infer capture from a webcam,
// microphone, an application name or an idle stream.
function sharesScreen(p) {
    if (!p || p["media.class"]!=="Video/Source" || p["media.role"]==="Camera") return false;
    return /^(screen|screencast|screencapture)$/i.test(p["media.role"] || "");
}
