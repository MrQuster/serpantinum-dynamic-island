import QtQuick
Item {
    property string text
    property string icon
    property int horizontalPadding
    property int maxTextWidth
    property color accentColor
    property color textColor
    signal clicked()
    implicitHeight: 30
    implicitWidth: 80
}
