"""Read a single explicitly selected task. No tools, reasoning, logs or writes."""
import json
import os
import sqlite3
import stat
import sys
import time
from contextlib import closing

from activity import client_root, gemini_logs, valid_session


def owned_file(path):
    info = path.lstat()
    if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid():
        raise ValueError("unavailable")
    return info


def connect(path):
    owned_file(path)
    db = sqlite3.connect(path.absolute().as_uri() + "?mode=ro", uri=True, timeout=0.06)
    db.execute("PRAGMA trusted_schema=OFF")
    db.execute("PRAGMA query_only=ON")
    db.execute("BEGIN")
    return db


def texts(items):
    if isinstance(items, str):
        return items
    if isinstance(items, list):
        return "\n".join(item["text"] for item in items if isinstance(item, dict)
                         and item.get("type") == "text" and isinstance(item.get("text"), str))
    return ""


def codex(root, sid):
    with closing(connect(root / "thread_history_1.sqlite")) as db:
        status, = db.execute("""SELECT status FROM thread_turns WHERE thread_id=?
            ORDER BY rollout_ordinal DESC LIMIT 1""", (sid,)).fetchone()
        rows = []
        for kind, raw in db.execute("""SELECT item_type, item_json FROM thread_items
                WHERE thread_id=? AND item_type IN ('userMessage','agentMessage')
                AND length(item_json)<=524288 ORDER BY rollout_ordinal DESC LIMIT 80""", (sid,)):
            item = json.loads(raw)
            if item.get("type") != kind:
                continue
            if kind == "userMessage":
                rows.append(("user", texts(item.get("content"))))
            else:
                rows.append(("assistant", item.get("text")))
        return {"completed":"complete", "failed":"taskError", "interrupted":"ai_stopped"}.get(status), rows


def opencode(root, sid):
    with closing(connect(root / "opencode.db")) as db:
        outcome, idle, busy = db.execute("""SELECT idle_outcome,time_idle,time_busy
            FROM session_v2 WHERE id=? AND time_archived IS NULL""", (sid,)).fetchone()
        rows = []
        for role, data in db.execute("""SELECT m.type,p.data FROM session_message m
                JOIN session_part p ON m.id=p.message_id AND m.session_id=p.session_id
                WHERE m.session_id=? AND m.type IN ('user','assistant') AND p.type='text'
                AND length(p.data)<=524288 ORDER BY m.seq DESC,p.ordinal DESC LIMIT 80""", (sid,)):
            part = json.loads(data)
            if not part.get("synthetic") and not part.get("ignored"):
                rows.append((role, part.get("text")))
        final = {"succeeded":"complete", "failed":"taskError", "cancelled":"ai_stopped"}
        return final.get(outcome) if idle and idle >= (busy or 0) else None, rows


def varint(data, pos):
    value = 0
    for shift in range(0, 70, 7):
        if pos >= len(data):
            break
        byte = data[pos]
        pos += 1
        value |= (byte & 127) << shift
        if byte < 128:
            return value, pos
    raise ValueError("bad varint")


def fields(data, allowed):
    # Minimal protobuf wire reader. Skip unrelated fields without decoding them.
    result = {}
    pos = 0
    while pos < len(data):
        tag, pos = varint(data, pos)
        number, wire = tag >> 3, tag & 7
        if not number:
            raise ValueError("bad tag")
        if wire == 0:
            value, pos = varint(data, pos)
        elif wire in (1, 2, 5):
            if wire == 2:
                size, pos = varint(data, pos)
            else:
                size = 8 if wire == 1 else 4
            if pos + size > len(data):
                raise ValueError("truncated")
            value = data[pos:pos + size] if number in allowed else None
            pos += size
        else:
            raise ValueError("unsupported format")
        if allowed.get(number) == wire:
            result.setdefault(number, []).append(value)
    return result


def visible_step(kind, payload):
    # CortexStep.user_input (19) or planner_response (20). Never stringify
    # a whole step: e.g. planner field 3 is private reasoning, NOT the reply.
    if kind not in (14, 15):
        return ""
    outer = fields(memoryview(payload), {1:0, kind + 5:2})
    if outer.get(1) != [kind] or len(outer.get(kind + 5, [])) != 1:
        return ""
    body = outer[kind + 5][0]
    if kind == 14:
        user = fields(body, {2:2, 3:2})
        chunks = [v for part in user.get(3, []) for v in fields(part, {1:2}).get(1, [])]
        chunks = chunks or user.get(2, [])
    else:
        answer = fields(body, {1:2, 8:2})
        chunks = answer.get(8) or answer.get(1, [])
    return "".join(bytes(value).decode("utf-8") for value in chunks)


def antigravity(root, sid):
    with closing(connect(root / "conversation_summaries.db")) as db:
        status, killed = db.execute("""SELECT status,killed FROM conversation_summaries
            WHERE conversation_id=?""", (sid,)).fetchone()
    folder = root / "conversations"
    if folder.is_symlink():
        raise ValueError("invalid path")
    with closing(connect(folder / (sid + ".db"))) as db:
        last, = db.execute("SELECT status FROM steps ORDER BY idx DESC LIMIT 1").fetchone()
        rows = []
        for kind, payload in db.execute("""SELECT step_type,step_payload FROM steps
                WHERE step_type IN (14,15) AND step_format=0 AND length(step_payload)<=524288
                ORDER BY idx DESC LIMIT 160"""):
            text = visible_step(kind, payload)
            if text:
                rows.append(("user" if kind == 14 else "assistant", text))
        if killed:
            return "ai_stopped", rows
        final = {3:"complete", 6:"ai_stopped", 7:"taskError", 12:"ai_stopped"}
        return final.get(last) if status == "CASCADE_RUN_STATUS_IDLE" else None, rows


def claude(root, sid):
    projects = root / "projects"
    if projects.is_symlink():
        raise ValueError("invalid path")
    paths = [f for f in projects.glob("*/" + sid + ".jsonl") if not f.parent.is_symlink()]
    if len(paths) != 1:
        raise ValueError("ambiguous session")
    path = paths[0]
    size = owned_file(path).st_size
    with path.open("rb") as stream:
        stream.seek(max(0, size - 2097152))
        if stream.tell():
            stream.readline(2097152)
        lines = stream.read(2097152).splitlines()
    rows = []
    for line in reversed(lines):
        try:
            record = json.loads(line)
        except ValueError:
            continue
        role = record.get("type")
        if (role not in ("user", "assistant") or record.get("sessionId") != sid
                or record.get("isMeta") or record.get("isSidechain")):
            continue
        msg = record.get("message") or {}
        if msg.get("role") == role:
            rows.append((role, texts(msg.get("content"))))
    return None, rows


def gemini(root, sid):
    # A short filename suffix alone is never sufficient to choose a session.
    paths = [p for key, p in gemini_logs(root, sid=sid) if key == sid]
    if len(paths) != 1 or owned_file(paths[0]).st_size > 8 * 1024 * 1024:
        raise ValueError("ambiguous or oversized log")
    messages = {}
    with paths[0].open("rb") as stream:
        if json.loads(stream.readline(4096)).get("sessionId") != sid:
            raise ValueError("changed session")
        for line in stream:
            if not line.endswith(b"\n"):
                break
            entry = json.loads(line)
            if entry.get("sessionId", sid) != sid or entry.get("$set", {}).get("sessionId", sid) != sid:
                raise ValueError("rotated session")
            if "$rewindTo" in entry:
                keys = list(messages)
                for key in keys[keys.index(entry["$rewindTo"]):]:
                    del messages[key]
            elif entry.get("id") and entry.get("type") in ("user", "gemini"):
                role = "user" if entry["type"]=="user" else "assistant"
                content = entry.get("displayContent") or entry.get("content")
                if isinstance(content, list):
                    content = "".join(p["text"] for p in content if isinstance(p, dict)
                                      and not p.get("thought") and isinstance(p.get("text"), str))
                messages[entry["id"]] = (role, content)
    return None, list(messages.values())[::-1]


READERS = {"gemini": gemini, "codex": codex, "opencode": opencode, "antigravity": antigravity, "claude": claude}


def snapshot(client, sid):
    if not valid_session(client, sid):
        raise ValueError("invalid session")
    root = client_root(client)
    if root.is_symlink() or root.stat().st_uid != os.getuid():
        raise ValueError("invalid source")
    final, entries = READERS[client](root, sid)
    rows = []
    remaining = 64000
    for role, text in entries:
        if not isinstance(text, str) or not text.strip():
            continue
        if remaining <= 0 or len(rows) >= 60:
            break
        if len(text) > remaining:
            text = "…" + text[-remaining:]
        remaining -= len(text)
        rows.append({"role":role, "text":text})
    return {"client":client, "session":sid, "final":final, "rows":rows[::-1]}


def main():
    # Only the selected view owns this pipe. No IDs or messages in argv.
    request = json.loads(sys.stdin.buffer.readline(512))
    client, sid = request["client"], request["session"]
    if not valid_session(client, sid):
        return 1
    previous = None
    while True:
        try:
            frame = snapshot(client, sid)
        except (OSError, sqlite3.Error, ValueError, TypeError, KeyError, AttributeError, RecursionError):
            frame = {"client":client, "session":sid, "rows":[], "error":True}
        if frame != previous:
            print(json.dumps(frame, ensure_ascii=True), flush=True)
            previous = frame
        time.sleep(2.5)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, TypeError, KeyError):
        sys.exit(1)
