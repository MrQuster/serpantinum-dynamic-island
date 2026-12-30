"""Local activity signals for Dynamic Island. No prompts, titles or credentials."""

import fnmatch
import json
import os
import re
import sqlite3
import stat
import time
from pathlib import Path

from adapters import BINARIES, describe, locate

HOME = Path.home()
PROCESSES = {
    "codex": "codex", "chatgpt": "codex", "claude": "claude",
    "claude-code": "claude", "opencode": "opencode", "antigravity": "antigravity",
    "antigravity-app": "antigravity", "agentapi": "antigravity", "agy": "antigravity",
    "gemini": "gemini", "ollama": "ollama",
}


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


def query(database, statement, args):
    try:
        if database.is_symlink() or not database.is_file() or database.stat().st_uid != os.getuid():
            return []
        conn = sqlite3.connect(database.as_uri() + "?mode=ro", uri=True, timeout=0.06)
        try:
            conn.execute("PRAGMA trusted_schema=OFF")
            conn.execute("PRAGMA query_only=ON")
            return conn.execute(statement, args).fetchall()
        finally:
            conn.close()
    except (sqlite3.Error, OSError, ValueError):
        return []


UUID = re.compile(r"[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}")


def valid_session(client, key):
    if not isinstance(key, str):
        return False
    if client == "opencode":
        return bool(re.fullmatch(r"ses_[a-zA-Z0-9_-]{8,64}", key))
    return client in ("codex", "claude", "antigravity", "gemini") and bool(UUID.fullmatch(key))


def client_root(client):
    return {
        "codex": Path(os.getenv("CODEX_HOME", HOME / ".codex")),
        "opencode": Path(os.getenv("XDG_DATA_HOME", HOME / ".local/share")) / "opencode",
        "gemini": HOME / ".gemini/tmp",
        "antigravity": HOME / ".gemini/antigravity",
        "claude": Path(os.getenv("CLAUDE_CONFIG_DIR", HOME / ".claude")),
    }[client]


def codex_sessions(root, now):
    # Interrupted or crashed clients sometimes leave an old turn inProgress.
    # Reject superseded turns and stale entries without reading any chat items.
    database = root / "thread_history_1.sqlite"
    return query(database, """
        SELECT t.thread_id FROM thread_turns t WHERE t.status='inProgress'
        AND t.completed_at IS NULL AND t.started_at BETWEEN ? AND ?
        AND NOT EXISTS (SELECT 1 FROM thread_turns newer
            WHERE newer.thread_id=t.thread_id AND newer.rollout_ordinal>t.rollout_ordinal)
        ORDER BY t.started_at DESC LIMIT 64""", (now - 12 * 3600, now + 60))


def codex_working(root, now):
    return bool(codex_sessions(root, now))


def opencode_sessions(root, now, *, ids=True):
    field = "id" if ids else "1"
    return query(root / "opencode.db", f"""
        SELECT {field} FROM session_v2 WHERE time_busy BETWEEN ? AND ?
        AND time_busy>coalesce(time_idle, 0) AND time_archived IS NULL
        AND time_suspended IS NULL ORDER BY time_busy DESC LIMIT 64""", ((now - 43200) * 1000, (now + 60) * 1000))


def opencode_working(root, now):
    return bool(opencode_sessions(root, now, ids=False))


def claude_sessions(root, now, proc=Path("/proc")):
    # Match the PID *and* Linux start ticks. PID reuse must not revive an
    # abandoned session. Never read project transcripts during discovery.
    folder = root / "sessions"
    if folder.is_symlink():
        return []
    result = []
    try:
        for path in folder.glob("[0-9]*.json"):
            if not path.stem.isdecimal() or len(path.stem) > 10:
                continue
            try:
                process = proc / path.stem
                if (process.stat().st_uid != os.getuid() or path.is_symlink()
                        or not path.is_file() or path.stat().st_uid != os.getuid()
                        or (process / "comm").read_text().strip() not in ("claude", "claude-code")):
                    continue
                start = (process / "stat").read_text().rsplit(")", 1)[1].split()[19]
                with path.open("rb") as f:
                    meta = json.loads(f.read(65536))
                if (isinstance(meta, dict) and meta.get("pid") == int(path.stem)
                        and str(meta.get("procStart")) == start and meta.get("status") == "busy"
                        and (now - 43200)*1000 <= meta.get("statusUpdatedAt", 0) <= (now+60)*1000
                        and valid_session("claude", meta.get("sessionId"))):
                    result.append((meta["sessionId"],))
            except (OSError, ValueError, IndexError, TypeError, RecursionError):
                continue
    except OSError:
        pass
    return result


def presence_locks():
    """An unlocked presence file can survive both a crash and a clean exit."""
    try:
        with open("/proc/locks", encoding="ascii") as locks:
            for line in locks:
                fields = line.split()
                if len(fields) < 6 or fields[1:4] != ["FLOCK", "ADVISORY", "WRITE"]:
                    continue
                major, minor, inode = fields[5].split(":")
                yield (int(major, 16), int(minor, 16), int(inode))
    except (OSError, ValueError):
        return


def antigravity_sessions(root, now):
    # A running cascade can spend minutes generating without touching a file.
    # Conversely IDLE can retain not_fully_idle and stale RUNNING steps.
    # Read only the lifecycle and match it to a live local session by inode.
    presence = root / "presence"
    if root.is_symlink() or presence.is_symlink():
        return []
    sessions = query(root / "conversation_summaries.db", """
        SELECT conversation_id FROM conversation_summaries
        WHERE last_modified_time >= datetime(?, 'unixepoch')
        AND unixepoch(last_modified_time) BETWEEN ? AND ?
        AND killed=0 AND status IN ('CASCADE_RUN_STATUS_RUNNING','CASCADE_RUN_STATUS_BUSY')
        ORDER BY last_modified_time DESC LIMIT 64""", (now - 43200, now - 43200, now + 60))
    candidates = {}
    for (key,) in sessions:
        if not valid_session("antigravity", key):
            continue
        try:
            info = (presence / (key + ".lock")).lstat()
        except OSError:
            continue
        if stat.S_ISREG(info.st_mode) and info.st_uid == os.getuid():
            candidates[(os.major(info.st_dev), os.minor(info.st_dev), info.st_ino)] = key
    held = set(presence_locks()) if candidates else set()
    return [(key,) for inode, key in candidates.items() if inode in held]


SOURCES = {"codex": codex_sessions, "antigravity": antigravity_sessions,
           "opencode": opencode_sessions, "claude": claude_sessions}


def gemini_logs(root, now=None, sid=None):
    """Only inspect the JSONL metadata header, never infer work from writes."""
    if root.is_symlink():
        return
    try:
        for project in root.iterdir():
            folder = project / "chats"
            if project.is_symlink() or folder.is_symlink():
                continue
            pattern = "session-*-" + sid[:8] + ".jsonl" if sid else "session-*.jsonl"
            for path in folder.glob(pattern):
                try:
                    info = path.lstat()
                    if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid():
                        continue
                    if now is not None and not 0 <= now-info.st_mtime < 12:
                        continue
                    with path.open("rb") as stream:
                        meta = json.loads(stream.readline(4096))
                    key = meta.get("sessionId")
                    if (valid_session("gemini", key) and "startTime" in meta
                            and path.stem.endswith("-" + key[:8])):
                        yield key, path
                except (OSError, ValueError, AttributeError, RecursionError):
                    continue
    except OSError:
        return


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
                        elif (not item.name.endswith("-shm") and item.is_file(follow_symlinks=False)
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
        sessions = []
        if key in live and available:
            state = "opened"
            if key in SOURCES:
                root = client_root(key)
                sessions = list(dict.fromkeys(sid for sid, in SOURCES[key](root, now)
                                               if valid_session(key, sid)))
            if sessions:
                state = "busy"
            elif key == "antigravity" and recent(root / "conversations", "*.db*", now):
                state = "recent"
            elif key == "claude" and recent(root / "projects", "*/*.jsonl", now):
                state = "recent"
            elif key == "gemini":
                root = client_root(key)
                sessions = sorted({sid for sid, _ in gemini_logs(root, now)})[:64]
                if sessions or recent(root, "*/chats/session-*.json", now):
                    state = "recent"
        result[key] = describe(key, exe)
        if sessions:
            result[key]["sessions"] = sessions
        result[key]["state"] = state if not available or result[key]["available"] else "noChat"
        if key == "antigravity" and result[key]["available"]:
            direct = os.path.basename(exe) == "agy"
            result[key]["direct"] = direct
            if not direct and not os.getenv("ANTIGRAVITY_LS_ADDRESS"):
                result[key].update(available=False, state="needsAgy")
        # A desktop-only client can run tasks without accepting island chat.
        if state in ("busy", "recent") and state != result[key]["state"]:
            result[key]["activity"] = state
    return result
