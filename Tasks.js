.pragma library

const states = {start:"starting", running:"busy", paused:"paused", success:"complete", error:"taskError"}
const icons = {build:"󰶮", download:"󰇚", agent:"󰚩", complete:"󰄬", taskError:"󰅚", paused:"󰏤", waiting:"󰔟"}
function icon(row) { return icons[row.state] || icons[row.source] || "󰔟"; }
function event(source, id, status, done, total, now) {
    if (!["build","download"].includes(source) || !Number.isSafeInteger(id) || id<0 ||
        typeof status!=="string" || !Object.prototype.hasOwnProperty.call(states,status)) return null;
    const measured = done !== undefined || total !== undefined;
    if (measured && (!Number.isSafeInteger(done) || !Number.isSafeInteger(total) ||
        done < 0 || total <= 0 || done > total)) return null;
    return {source, id:"ipc-"+source+"-"+id, number:id, state:states[status],
            percent:measured ? Math.floor(100*done/total) : -1,
            expires:now + (["success","error"].includes(status) ? 6000 : 600000)};
}
function merge(input, row, now) {
    const other = input.filter(r=>r.expires>now && r.id!==row.id);
    if (other.length>=32) return null;
    return other.concat(row);
}
function order(rows, preferred) {
    function rank(r) {
        if (r.state==="taskError") return 0;
        if (r.state==="complete") return 1;
        if (r.state==="recent" || r.state==="waiting") return 6;
        if (r.state==="paused") return 5;
        return r.source===preferred ? 2 : r.percent>=0 ? 3 : 4;
    }
    // Qt's JS sort can permute equal entries while the pointer is down.
    return rows.map((row,index)=>({row,index})).sort((a,b)=>
        rank(a.row)-rank(b.row) || a.index-b.index).map(entry=>entry.row);
}
