import QtQuick
Item {
    property string icon
    property int size
    property int cornerRadius
    property int iconFontSize
    property color accentColor
    property color textColor
    property bool action_highlight: false
    readonly property bool pressed: hit.pressed
    signal clicked()
    implicitWidth: size
    implicitHeight: size
    MouseArea {
        id: hit
        anchors.fill: parent
        onClicked: parent.clicked()
    }
}
