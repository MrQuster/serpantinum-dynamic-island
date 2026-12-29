pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.impl as Controls
import qs.sdk

Item {
    id: mark
    required property string brand
    required property color ink
    property int size: 18
    implicitWidth: size
    implicitHeight: size
    readonly property string asset: {
        const alias = {anthropic:"claude",copilot:"githubcopilot",samba:"sambanova"};
        const name=Object.prototype.hasOwnProperty.call(alias,brand) ? alias[brand] : brand;
        if (name==="aider") return "aider.png";
        if (!["codex","claude","opencode","antigravity","gemini","ollama","cursor","githubcopilot",
              "lmstudio","qwen","kiro","goose","droid","llamacpp","openai","openrouter","deepseek",
              "mistral","groq","xai","together","fireworks","cerebras","nvidia","perplexity",
              "sambanova","zai","vllm"].includes(name)) return "";
        return name+".svg";
    }
    Controls.IconImage {
        anchors.fill: parent
        visible: !!mark.asset
        source: mark.asset ? Qt.resolvedUrl("brands/"+mark.asset) : ""
        sourceSize: Qt.size(mark.size*2, mark.size*2)
        color: mark.brand==="aider" ? "transparent" : mark.ink
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
    PluginIcon {
        anchors.centerIn: parent
        visible: !mark.asset
        text: "󰒃"
        font.pixelSize: mark.size
        color: mark.ink
    }
}
