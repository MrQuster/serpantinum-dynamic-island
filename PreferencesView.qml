import QtQuick

Preferences {
    required property int limit
    embedded: true
    viewportLimit: limit
}
