import QtQuick
import QtQuick.Controls

Flickable {
    id: view
    required property var plugin
    required property int limit
    readonly property bool menuOpen: page.menuOpen
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    contentWidth: width
    contentHeight: page.implicitHeight
    implicitHeight: Math.min(contentHeight, limit)
    interactive: contentHeight > height
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
    Preferences {
        id: page
        plugin: view.plugin
        width: view.width - (view.interactive ? Math.round(plugin.s(10)) : 0)
        onSectionChanged: view.contentY = 0
    }
}
