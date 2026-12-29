.pragma library
function panelOutput(screens, requested) {
    const names = (screens || []).map(s => s ? String(s.name || "") : "").filter(Boolean);
    return names.includes(requested) ? requested : (names[0] || "");
}
function bounds(screenW, screenH, scale, desiredGap) {
    const f = Number.isFinite(scale) && scale > 0 ? scale : 1;
    const w = Math.max(1, Math.floor(Number(screenW) || 1));
    const h = Math.max(1, Math.floor(Number(screenH) || 1));
    const requested = Number.isFinite(Number(desiredGap)) ? Math.max(0,Math.round(desiredGap)) : 0;
    const gap = Math.max(0, Math.min(requested, Math.floor((w-300*f)/2), Math.floor((h-340*f)/2)));
    return {gap, width:Math.max(1,w-2*gap), height:Math.max(1,h-gap)};
}
function boundedWidth(requested, available) { return Math.max(1, Math.min(requested, available)); }

// Both layer surfaces share the compositor's usable area. Locate the fixed
// window in that area before adding the animated capsule's local position.
function frameOrigin(frame, width, height) {
    const x = frame.anchors.left ? frame.margins.left
        : frame.anchors.right ? width - frame.width - frame.margins.right
        : Math.floor((width - frame.width) / 2);
    const y = frame.anchors.top ? frame.margins.top : height - frame.height - frame.margins.bottom;
    return {x, y};
}
