"""Declarative registry. Presence, chat support and command access are separate.

The registry comes from the plugin, never from imported user layouts or IPC.
The UI consumes these capabilities without an independent client list.
"""
from dataclasses import dataclass
import os
from pathlib import Path
import shutil


@dataclass(frozen=True)
class Adapter:
    name: str
    binaries: tuple
    chat: bool = False
    access: bool = False
    catalog: str = ""
    short: str = ""


CLIENTS = {
    "codex": Adapter("ChatGPT · Codex", ("codex","/usr/lib/chatgpt/resources/codex"),
                     True, True, "codex", "ChatGPT"),
    "claude": Adapter("Claude Code", ("claude",), True, True, "aliases", "Claude"),
    "opencode": Adapter("OpenCode", ("opencode","~/.opencode/bin/opencode"), True, True, "opencode"),
    "antigravity": Adapter("Antigravity", ("agy","agentapi","~/.gemini/antigravity/bin/agentapi",
                                         "antigravity","antigravity-app"), True, True, "agy"),
    "gemini": Adapter("Gemini CLI", ("gemini",), True, True, "aliases", "Gemini"),
    "ollama": Adapter("Ollama", ("ollama",), True, False, "ollama"),
    "aider": Adapter("Aider", ("aider",), True, False, "aider"),
    "cursor": Adapter("Cursor", ("cursor-agent","agent","cursor","/opt/Cursor/cursor"), catalog="cursor"),
    "copilot": Adapter("GitHub Copilot CLI", ("copilot",)),
    "lmstudio": Adapter("LM Studio", ("lms","lm-studio","lmstudio")),
    "qwen": Adapter("Qwen Code", ("qwen",)),
    "kiro": Adapter("Kiro CLI", ("kiro-cli",)),
    "goose": Adapter("Goose", ("goose",)),
    "droid": Adapter("Factory Droid", ("droid",)),
    "llamacpp": Adapter("llama.cpp", ("llama-cli","llama-server")),
}
BINARIES = {key: item.binaries for key,item in CLIENTS.items()}


def locate(provider):
    for entry in BINARIES.get(provider, ()):
        candidates = [entry]
        if "/" not in entry:
            candidates.extend(base+"/"+entry for base in (
                "~/.local/bin","~/.npm-global/bin","~/.bun/bin","~/.nix-profile/bin",
                "~/.local/share/pnpm","~/.volta/bin","~/.cargo/bin"))
        for candidate in candidates:
            found = shutil.which(os.path.expanduser(candidate))
            if not found or not os.path.isabs(found) or not os.path.isfile(found):
                continue
            # "agent" by itself is not specific to Cursor.
            if entry == "agent" and "cursor" not in os.path.realpath(found).lower():
                continue
            return found
    return None


def describe(key, exe):
    adapter = CLIENTS[key]
    binary = Path(exe).name if exe else ""
    chat = adapter.chat and bool(binary)
    catalog = adapter.catalog
    if key == "antigravity" and binary not in ("agy","agentapi"):
        chat = False
        catalog = ""
    if key == "cursor" and binary not in ("cursor-agent","agent"):
        catalog = ""
    return dict(name=adapter.name, short=adapter.short or adapter.name, installed=bool(exe),
                available=chat, access=chat and adapter.access, catalog=catalog)
