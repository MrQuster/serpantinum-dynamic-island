import QtQuick
import qs.sdk

QuickToggle {
    readonly property var m: plugin?.main || null
    checked: !!m && !m.hidden
    icon: "󰎆"
    text: "Dynamic Island"
    onClicked: {
        if (!m || m.sessionLocked) return;
        if (m.hidden) { m.hidden=false; m.sync(); }
        else m.hide();
    }
    onRightClicked: if (m && !m.sessionLocked) {
        plugin.shell.close("system");
        m.openBuilder();
    }
}
