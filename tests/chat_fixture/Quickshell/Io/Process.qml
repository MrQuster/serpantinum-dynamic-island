import QtQuick
QtObject {
    property var command: []
    objectName: command.length ? command[command.length-1] : ""
    property bool running: false
    property QtObject stdout
    property bool stdinEnabled: false
    property string input: ""
    property int termCount: 0
    signal started()
    signal exited(int code, int status)
    function write(text) { input = text; }
    function signal(value) { if (value === 15) ++termCount; }
}
