"""Local private chat file and explicitly requested shelf archives."""
import json
import os
from pathlib import Path
import stat
import sys
import tempfile
from urllib.parse import unquote, urlsplit
from zipfile import ZipFile, ZIP_DEFLATED


def directory(root, name):
    folder = root / name
    folder.mkdir(mode=0o700, parents=True, exist_ok=True)
    meta = folder.lstat()
    if not stat.S_ISDIR(meta.st_mode) or meta.st_uid != os.getuid():
        raise ValueError("unsafe directory")
    folder.chmod(0o700)
    return folder


def prepare(root, erase=False):
    path = directory(root, "private") / "chat.json"
    if erase:
        path.unlink(missing_ok=True)
        return
    try:
        fd = os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600)
    except FileExistsError:
        meta = path.lstat()
        if (not stat.S_ISREG(meta.st_mode) or meta.st_uid != os.getuid()
                or meta.st_nlink != 1 or meta.st_size > 8000000):
            raise ValueError("unsafe history")
        path.chmod(0o600)
    else:
        with os.fdopen(fd, "w") as stream:
            stream.write("{}")


def archive(root, urls):
    if not isinstance(urls, list) or not 1 <= len(urls) <= 256:
        raise ValueError("empty or too many files")
    folder = directory(root, "archives")
    total = 0
    output = tempfile.NamedTemporaryFile(dir=folder, prefix="Island-", suffix=".zip", delete=False)
    try:
        with output, ZipFile(output, "w", ZIP_DEFLATED, compresslevel=2) as zipped:
            names = set()
            for url in urls:
                parsed = urlsplit(url)
                if (parsed.scheme != "file" or parsed.netloc or parsed.query or parsed.fragment
                        or not parsed.path.startswith("/")):
                    raise ValueError("local files only")
                path = Path(unquote(parsed.path, errors="strict"))
                if not stat.S_ISREG(path.lstat().st_mode) or "\\" in path.name:
                    raise ValueError("regular files only")
                name = path.name
                count = 1
                while name.casefold() in names:
                    count += 1
                    name = f"{path.stem} ({count}){path.suffix}"
                names.add(name.casefold())
                fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
                with os.fdopen(fd, "rb") as source:
                    if not stat.S_ISREG(os.fstat(fd).st_mode):
                        raise ValueError("regular files only")
                    with zipped.open(name, "w") as dest:
                        while chunk := source.read(1024 * 512):
                            total += len(chunk)
                            if total > 512 * 1024 * 1024:
                                raise ValueError("archive too large")
                            dest.write(chunk)
        return Path(output.name).as_uri()
    except BaseException:
        Path(output.name).unlink(missing_ok=True)
        raise


if __name__ == "__main__":
    try:
        operation, base = sys.argv[1:]
        if operation in ("prepare", "erase"):
            prepare(Path(base), operation == "erase")
        elif operation == "archive":
            print(archive(Path(base), json.loads(sys.stdin.readline(1048576))), flush=True)
        else:
            raise ValueError()
    except (ValueError, OSError, RuntimeError, TypeError, AttributeError, RecursionError):
        sys.exit(1)
