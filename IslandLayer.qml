import QtQuick

// The old and new views share the same centre. Fade the outgoing view before
// the rounded clip reaches it, including when a transition is reversed.
Item {
    id: layerItem
    required property bool active
    required property int ms
    required property bool atBottom
    required property real inset
    x: Math.round((parent.width - width) / 2)
    y: atBottom ? Math.round(parent.height - height - inset) : inset
    visible: opacity > 0 && (active || fade.running)
    enabled: active && opacity > 0
    opacity: 0

    function updateOpacity() {
        fade.stop();
        if (ms <= 0 || opacity === (active ? 1 : 0)) {
            opacity = active ? 1 : 0;
            return;
        }
        // Sample the new state here. Bound animation targets can still hold
        // the previous state when a quick reversal fires onActiveChanged.
        hold.duration = active && opacity === 0 ? Math.min(80, Math.round(ms * 0.31)) : 0;
        blend.from = opacity;
        blend.to = active ? 1 : 0;
        blend.duration = active ? Math.round(ms * 0.59) : Math.min(80, Math.round(ms * 0.31));
        fade.start();
    }
    onActiveChanged: updateOpacity()
    onMsChanged: if (!ms) updateOpacity()
    Component.onCompleted: if (!ms) updateOpacity()
    SequentialAnimation {
        id: fade
        // Leave the original text at its native scale. On immediate reversal
        // resume from its current opacity without a second entrance delay.
        PauseAnimation { id: hold }
        NumberAnimation {
            id: blend
            target: layerItem
            property: "opacity"
            easing.type: Easing.OutQuad
        }
    }
}
