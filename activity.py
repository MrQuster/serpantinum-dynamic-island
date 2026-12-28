"""Local activity signals for Dynamic Island. No prompts, titles or credentials."""

import fnmatch
import os
import shutil
import sqlite3
import time
from pathlib import Path

HOME = Path.home()
BINARIES = {
    "codex": ("codex", "/usr/lib/chatgpt/resources/codex", "~/.local/bin/codex",
              "~/.npm-global/bin/codex"),
    "claude": ("claude", "~/.local/bin/claude", "~/.npm-global/bin/claude"),
    "opencode": ("opencode", "~/.opencode/bin/opencode", "~/.local/bin/opencode"),
    "antigravity": ("agy", "~/.local/bin/agy", "agentapi", "~/.gemini/antigravity/bin/agentapi"),
    "gemini": ("gemini", "~/.npm-global/bin/gemini", "~/.local/bin/gemini"),
    "ollama": ("ollama", "~/.local/bin/ollama"),
}
PROCESSES = {
    "codex": "codex", "chatgpt": "codex", "claude": "claude",
    "claude-code": "claude", "opencode": "opencode", "antigravity": "antigravity",
    "antigravity-app": "antigravity", "agy": "antigravity", "gemini": "gemini", "ollama": "ollama",
}


def locate(provider):
    for entry in BINARIES.get(provider, ()):
        found = shutil.which(os.path.expanduser(entry))
        if found and os.path.isabs(found):
            return found
    return None


def running():
    """Read process names only. Never collect command arguments or environments."""
    uid = os.getuid()
    live = set()
    try:
        processes = list(Path("/proc").iterdir())
    except OSError:
        return live
    for directory in processes:
        if not directory.name.isdecimal():
            continue
        try:
            if directory.stat().st_uid != uid:
                continue
            name = (directory / "comm").read_text(errors="replace").strip().lower()
        except OSError:
            continue
        if name in PROCESSES:
            live.add(PROCESSES[name])
    return live


def scalar(database, statement, args):
    if not database.is_file():
        return False
    try:
        conn = sqlite3.connect(database.as_uri() + "?mode=ro", uri=True, timeout=0.06)
        try:
            conn.execute("PRAGMA query_only=ON")
            return bool(conn.execute(statement, args).fetchone())
        finally:
            conn.close()
    except (sqlite3.Error, OSError, ValueError):
        return False


def codex_working(root, now):
    # Interrupted or crashed clients sometimes leave an old turn inProgress.
    # Reject superseded turns and stale entries without reading any chat items.
    database = root / "thread_history_1.sqlite"
    return scalar(database, """
        SELECT 1 FROM thread_turns t WHERE t.status='inProgress'
        AND t.completed_at IS NULL AND t.started_at BETWEEN ? AND ?
        AND NOT EXISTS (SELECT 1 FROM thread_turns newer
            WHERE newer.thread_id=t.thread_id AND newer.rollout_ordinal>t.rollout_ordinal)
        LIMIT 1""", (now - 12 * 3600, now + 60))


def opencode_working(root, now):
    return scalar(root / "opencode.db", """
        SELECT 1 FROM session_v2 WHERE time_busy BETWEEN ? AND ?
        AND time_busy>coalesce(time_idle, 0) AND time_archived IS NULL
        AND time_suspended IS NULL LIMIT 1""", ((now - 43200) * 1000, (now + 60) * 1000))


def recent(folder, pattern, now):
    # These clients do not all publish a reliable busy state. A file timestamp
    # is a short-lived hint and must not be labelled as a running task.
    def visit(directory, components):
        try:
            with os.scandir(directory) as entries:
                for item in entries:
                    if not fnmatch.fnmatchcase(item.name, components[0]):
                        continue
                    try:
                        if len(components) > 1:
                            if item.is_dir(follow_symlinks=False) and visit(item.path, components[1:]):
                                return True
                        elif (item.is_file(follow_symlinks=False)
                              and 0 <= now - item.stat(follow_symlinks=False).st_mtime < 12):
                            return True
                    except OSError:
                        continue
        except OSError:
            pass
        return False

    return not folder.is_symlink() and visit(folder, pattern.split("/"))



def providers(watch=True):
    now = time.time()
    live = running() if watch else set()
    result = {}
    for key in BINARIES:
        exe = locate(key)
        available = bool(exe)
        state = "ready" if available else "missing"
        if key in live:
            state = "opened"
            if key == "codex" and codex_working(Path(os.getenv("CODEX_HOME", HOME / ".codex")), now):
                state = "busy"
            if key == "opencode" and opencode_working(
                    Path(os.getenv("XDG_DATA_HOME", HOME / ".local/share")) / "opencode", now):
                state = "busy"
            if key == "antigravity" and recent(HOME / ".gemini/antigravity/conversations", "*.db*", now):
                state = "recent"
            if key == "claude" and recent(HOME / ".claude/projects", "*/*.jsonl", now):
                state = "recent"
            if key == "gemini" and recent(HOME / ".gemini/tmp", "*/chats/session-*.json", now):
                state = "recent"
        result[key] = {"available": available, "state": state}
        if key == "antigravity" and exe:
            direct = os.path.basename(exe) == "agy"
            result[key]["direct"] = direct
            if not direct and not os.getenv("ANTIGRAVITY_LS_ADDRESS"):
                result[key].update(available=False, state="needsAgy")
    return result
