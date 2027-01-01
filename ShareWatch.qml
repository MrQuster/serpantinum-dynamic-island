import QtQuick
import Quickshell.Services.Pipewire
import "Native.js" as Native

Item {
    id: watch
    visible: false
    // Read link state and media classification only. No capture, polling or process lookup.
    readonly property var links: [...Pipewire.linkGroups.values]
    readonly property bool sharing: links.some(link=>link && link.state===PwLinkState.Active
        && link.source && link.target && Native.sharesScreen(link.source.properties))
    PwObjectTracker {
        objects: watch.links.concat(watch.links.map(link=>link?.source)).filter(Boolean)
    }
}
