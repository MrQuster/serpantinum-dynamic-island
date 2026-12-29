"""Opt-in activity sources. No command lines, file contents or network access."""
import json
import os
from pathlib import Path
import sys
import time

import downloads

TOOLS = {
    "make": "Make", "gmake": "Make", "ninja": "Ninja", "cmake": "CMake",
    "cargo": "Cargo", "rustc": "Rust", "gcc": "GCC", "g++": "G++",
    "clang": "Clang", "clang++": "Clang", "cc1": "GCC", "cc1plus": "G++",
    "javac": "Java", "meson": "Meson", "zig": "Zig", "go-build": "Go",
    "xbuild": "MSBuild", "ld.lld": "LLD", "ld.bfd": "GNU ld",
}


def processes(proc=Path("/proc")):
    """Use only same-user process names, state, parent, birth tick and exit status."""
    uid = os.getuid()
    found = {}
    with os.scandir(proc) as entries:
        for entry in entries:
            if not entry.name.isdecimal():
                continue
            try:
                if entry.stat(follow_symlinks=False).st_uid != uid:
                    continue
                data = (Path(entry.path) / "stat").read_text(errors="replace")
                pid, _, tail = data.partition("(")
                name, _, fields = tail.rpartition(") ")
                fields = fields.split()
                state = fields[0]
                status = ("paused" if state in ("T", "t") else
                          "complete" if state == "Z" and len(fields) >= 50 and fields[49] == "0" else
                          "taskError" if state == "Z" and len(fields) >= 50 else "busy")
                found[int(pid)] = (int(fields[1]), TOOLS.get(name), fields[19], status)
            except (OSError, IndexError, ValueError):
                continue
    return found


def roots(table):
    """Show one card per build tree, not one per compiler worker."""
    for pid, (parent, tool, birth, state) in table.items():
        if not tool:
            continue
        seen = {pid}
        while parent in table and parent not in seen:
            seen.add(parent)
            parent, ancestor, _, _ = table[parent]
            if ancestor:
                break
        else:
            yield f"b{pid}-{birth}", tool, state


class Builds:
    def __init__(self):
        self.seen = set()

    def poll(self, now):
        jobs, seen = [], set()
        for ident, tool, state in roots(processes()):
            seen.add(ident)
            if state == "busy" and ident not in self.seen:
                state = "starting"
            if state in ("complete", "taskError") and ident not in self.seen:
                continue
            jobs.append(dict(id=ident, source="build", title=tool, state=state))
        self.seen = seen
        return jobs[:32]


class Transfers:
    def __init__(self, names):
        self.folder = downloads.download_dir()
        self.names = names
        self.before = downloads.snapshot(self.folder)
        self.last = time.monotonic()
        self.active = {}

    def poll(self, now):
        current = downloads.snapshot(self.folder)
        result = []
        for name, item in current.items():
            old = self.before.get(name)
            if old and old.identity != item.identity:
                self.active.pop(name, None)
                old = None
            if old and item.size > old.size:
                self.active[name] = now
            if now - self.active.get(name, now - 61) > 60:
                self.active.pop(name, None)
                continue
            diff = max(0, item.size - old.size) if old else 0
            state = "busy" if diff else "waiting"
            result.append(self.row(name, item, state, round(diff / max(.01, now - self.last))))
        for name, old in self.before.items():
            if name not in current:
                self.active.pop(name, None)
                # Only a matching inode at the final path confirms success.
                if downloads.status(self.folder, {name: old}, {}, 1):
                    result.append(self.row(name, old, "complete", 0))
            old.close()
        self.before, self.last = current, now
        return result

    def row(self, name, item, state, speed):
        return dict(id="d%d-%d" % item.identity, source="download", state=state,
                    title=Path(name).stem[:96] if self.names else "", size=item.size, speed=speed)


def watch(sources):
    previous = []
    ended = {}
    while True:
        now = time.monotonic()
        rows = [row for source in sources for row in source.poll(now)]
        for row in rows:
            if row["state"] in ("complete", "taskError"):
                ended.setdefault(row["id"], (now + 5, row))
        ended = {k: v for k, v in ended.items() if v[0] > now}
        rows = [r for r in rows if r["state"] not in ("complete", "taskError")]
        rows.extend(r for _, r in ended.values())
        if rows != previous:
            print(json.dumps(rows), flush=True)
            previous = rows
        time.sleep(1.6 if rows else 2.5)


if __name__ == "__main__":
    args = sys.argv[1:]
    sources = []
    if "build" in args:
        sources.append(Builds())
    if "download" in args:
        sources.append(Transfers("names" in args))
    if sources:
        watch(sources)
