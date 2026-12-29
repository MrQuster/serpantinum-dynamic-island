import QtQuick

Preferences {
    required property int limit
    embedded: true
    section: Math.max(0,pages.findIndex(p=>p.key===plugin.main.settingsStart))
    viewportLimit: limit
}
