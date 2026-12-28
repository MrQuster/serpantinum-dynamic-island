.pragma library

// Quickshell requires both an inline action and a server advertisement.
// Serpantinum 2.8.0 does not expose/enable the latter. Fail closed rather
// than reporting that a reply was sent when the server cannot forward it.
function live(preview, entry) {
    return !!(preview && entry && entry.tracked === true && entry.lastGeneration !== true);
}

function replyAllowed(preview, entry, notifications) {
    return live(preview, entry) && !!notifications &&
        notifications.inlineReplySupported === true &&
        entry.hasInlineReply === true && typeof entry.sendInlineReply === "function";
}

function defaultAction(preview, entry) {
    if (!live(preview, entry) || !entry.actions) return null;
    return Array.from(entry.actions).find(item => item && item.identifier === "default"
        && typeof item.invoke === "function") || null;
}
