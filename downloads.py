"""Observe browser temporary files, using metadata only (never read file contents)."""

import json
import os
import re
import shutil
import stat
import subprocess
import time
from pathlib import Path

EXTENSIONS = (".part", ".crdownload", ".download")
MAX_TRACKED = 128


def download_dir():
    home = Path.home()
    if shutil.which("xdg-user-dir"):
        try:
            folder = Path(subprocess.check_output(["xdg-user-dir", "DOWNLOAD"], timeout=2,
                                                  text=True, stderr=subprocess.DEVNULL).rstrip("\n"))
            if folder.is_absolute():
                return None if folder in (home, Path("/")) else folder
        except (OSError, subprocess.SubprocessError, UnicodeError):
            pass
    # Minimal standalone XDG fallback: data only, never source a shell file.
    config = Path(os.environ.get("XDG_CONFIG_HOME") or home / ".config")
    if not config.is_absolute():
        config = home / ".config"
    try:
        with (config / "user-dirs.dirs").open(encoding="utf-8") as stream:
            for line in stream:
                match = re.fullmatch(r'\s*XDG_DOWNLOAD_DIR="([^"\\]*)"\s*(?:#.*)?', line.rstrip("\n"))
                if not match:
                    continue
                raw = match[1]
                if raw == "$HOME" or raw.startswith("$HOME/"):
                    raw = str(home) + raw[5:]
                folder = Path(raw)
                if folder.is_absolute():
                    return None if folder in (home, Path("/")) else folder
    except (OSError, UnicodeError):
        pass
    return home / "Downloads"


class Sample:
    """On Linux hold an O_PATH handle to prevent inode reuse across two scans."""
    def __init__(self, path, metadata):
        self.size = metadata.st_size
        self.identity = (metadata.st_dev, metadata.st_ino)
        self.fd = None
        if not hasattr(os, "O_PATH") or metadata.st_nlink != 1:
            return
        fd = None
        try:
            fd = os.open(path, os.O_PATH | os.O_NOFOLLOW)
            info = os.fstat(fd)
            if ((info.st_dev, info.st_ino) == self.identity and stat.S_ISREG(info.st_mode)
                    and info.st_nlink == 1):
                self.fd, fd = fd, None
        except OSError:
            pass
        finally:
            if fd is not None:
                os.close(fd)

    def close(self):
        if self.fd is not None:
            os.close(self.fd)
            self.fd = None

    def __del__(self):
        self.close()


def snapshot(folder):
    items = {}
    if folder is None:
        return items
    try:
        with os.scandir(folder) as paths:
            for entry in paths:
                if not entry.name.endswith(EXTENSIONS):
                    continue
                try:
                    info = entry.stat(follow_symlinks=False)
                    if stat.S_ISREG(info.st_mode):
                        items[entry.name] = Sample(entry.path, info)
                        if len(items) >= MAX_TRACKED:
                            break
                except OSError:
                    continue
    except OSError:
        pass
    return items


def status(folder, previous, current, elapsed):
    growing = []
    for name, sample in current.items():
        old = previous.get(name)
        if old and old.identity == sample.identity and sample.size > old.size:
            growing.append((sample.size - old.size, name, sample.size))
    if growing:
        diff, name, size = max(growing)
        return {"name": Path(name).stem, "bytes": size, "speed": round(diff / max(.01, elapsed)),
                "count": len(growing), "done": False}
    for name, old in previous.items():
        if name in current or old.fd is None:
            continue
        final_path = folder / Path(name).stem
        if final_path.name.endswith(EXTENSIONS):
            continue
        try:
            final = final_path.lstat()
            if (not (folder / name).exists() and stat.S_ISREG(final.st_mode) and
                    final.st_nlink == 1 and (final.st_dev, final.st_ino) == old.identity):
                return {"name": final_path.name, "bytes": final.st_size, "speed": 0,
                        "count": 1, "done": True}
        except OSError:
            pass
    return None


if __name__ == "__main__":
    folder = download_dir()
    if folder is None:
        raise SystemExit(0)
    before = snapshot(folder)
    start = time.monotonic()
    while True:
        time.sleep(1.6)
        after = snapshot(folder)
        now = time.monotonic()
        change = status(folder, before, after, now - start)
        if change:
            print(json.dumps(change), flush=True)
        for item in before.values():
            item.close()
        start, before = now, after
