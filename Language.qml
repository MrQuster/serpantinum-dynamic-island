import QtQuick
import Quickshell.Io
import "Options.js" as Options

// The SDK handles the shell language, including the English fallback.
// A manual override reads only this plugin's bundled, allow-listed catalogue.
QtObject {
    id: catalog
    required property var plugin
    readonly property string choice: Options.read(plugin, "language")
    readonly property FileView file: FileView {
        path: catalog.plugin && catalog.choice !== "systemLanguage"
            ? catalog.plugin.path + "/i18n/" + catalog.choice + ".json" : ""
        blockLoading: true
        printErrors: false
    }
    readonly property var messages: {
        if (!file.path) return {};
        try { return JSON.parse(file.text()); }
        catch (_) { return {}; }
    }
    function t(key) {
        if (typeof messages[key] === "string") return messages[key];
        return plugin ? plugin.t(key) : key;
    }
}
