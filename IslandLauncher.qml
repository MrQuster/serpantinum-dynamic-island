import QtQuick
import qs.sdk
import "Native.js" as Native
import "Studio.js" as Design

LauncherProvider {
    id: provider
    readonly property var m: plugin?.main || null
    function query(text) {
        if (!m?.ready || m.sessionLocked) return [];
        const layout=m.designFor(m.commandOutput());
        const allowed=id=>id==="settings" || id==="studio" || m.canOpen(id,layout);
        return Native.commands(text,allowed,m.clock.active).map(c=>({
            id:c.id, minutes:c.minutes, icon:Design.icons[c.id] || "󰒓",
            title:m.tr(c.id)+(c.minutes ? " · "+c.minutes+" "+m.tr("minutes") : ""),
            subtitle:"island "+c.id+(c.minutes ? " "+c.minutes : "")
        }));
    }
    function activate(item) {
        if (!item || !query(item.id+(item.minutes ? " "+item.minutes : ""))
                .some(c=>c.id===item.id && c.minutes===item.minutes)) return false;
        if (item.id==="studio") m.openBuilder();
        else if (item.id==="settings") m.showSettings(true);
        else if (item.id==="chat") return m.showChat(true);
        else if (m.showPage(item.id,true)) {
            if (item.minutes && !m.clock.active) {
                m.clock.select("timer");
                m.clock.minutes=item.minutes;
                m.clock.toggle();
            }
        } else return false;
        return true;
    }
}
