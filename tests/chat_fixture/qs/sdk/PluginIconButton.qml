import QtQuick
Item {
    property string icon
    property int size
    property int cornerRadius
    property int iconFontSize
    property color accentColor
    property color textColor
    signal clicked()
    implicitWidth: size
    implicitHeight: size
}
