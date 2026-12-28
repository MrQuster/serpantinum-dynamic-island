import QtQuick

Item {
    id: source
    required property var urls
    required property var manager
    readonly property bool hovered: hover.hovered
    property var payload: []
    property int operation: Qt.CopyAction
    property int sequence: 0
    HoverHandler { id: hover; cursorShape: gesture.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor }
    DragHandler {
        id: gesture
        acceptedButtons: Qt.LeftButton
        target: null
        onActiveChanged: {
            if (active) {
                source.payload = source.urls.slice();
                source.operation = source.manager.moveFiles ? Qt.MoveAction : Qt.CopyAction;
            }
            source.Drag.active = active;
        }
    }
    Drag.dragType: Drag.Automatic
    // Qt native drags prefer Move when it is offered. Never offer it in copy mode.
    Drag.supportedActions: source.operation === Qt.MoveAction ? Qt.MoveAction | Qt.CopyAction : Qt.CopyAction
    Drag.proposedAction: source.operation
    Drag.mimeData: ({ "text/uri-list": source.payload })
    Drag.onDragStarted: sequence = manager.beginDrag(payload, operation)
    Drag.onDragFinished: action => {
        // The destination performs the operation. Defer removing any rows
        // until the native drag has returned and released this delegate.
        Qt.callLater(manager.finishDrag, sequence, action);
    }
}
