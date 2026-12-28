"""KDE Connect adapter. Send a single local file only to a reachable paired device."""

import json
import os
from pathlib import Path
import re
import subprocess
import sys
from urllib.parse import unquote, urlsplit

DEVICE_ID = re.compile(r"[A-Za-z0-9_-]{4,128}")


def run(*args):
    return subprocess.run(list(args), text=True, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                          stdin=subprocess.DEVNULL, timeout=6, check=True).stdout.strip()


def paired():
    ids = run("kdeconnect-cli", "--list-available", "--id-only").splitlines()
    return list(dict.fromkeys(value for value in ids if DEVICE_ID.fullmatch(value)))


def display_name(device):
    try:
        result = run("busctl", "--user", "--json=short", "get-property", "org.kde.kdeconnect",
                     "/modules/kdeconnect/devices/" + device, "org.kde.kdeconnect.device", "name")
        name = json.loads(result)["data"]
        if isinstance(name, str) and name.strip():
            return " ".join(name.split())[:80]
    except (ValueError, KeyError, OSError, subprocess.SubprocessError):
        pass
    return "KDE Connect · " + device[-6:]


def local_file(uri):
    if (not isinstance(uri, str) or re.search(r"[\x00-\x1f\x7f?#]|%(?![0-9a-fA-F]{2})", uri)
            or not re.match(r"file://(?:localhost)?/", uri, re.I)):
        raise ValueError("local file URL required")
    parsed = urlsplit(uri)
    decoded = unquote(parsed.path, errors="strict")
    if (parsed.netloc.lower() not in ("", "localhost") or re.search(r"%2f", parsed.path, re.I)
            or re.search(r"[\x00-\x1f\x7f]", decoded) or any(p in (".", "..") for p in decoded.split("/"))):
        raise ValueError("invalid local path")
    path = Path(decoded)
    if path.is_symlink() or not path.is_file():
        raise ValueError("regular file required")
    return path


def dispatch(args):
    if args == ["list"]:
        return {"devices": [{"id": key, "name": display_name(key)} for key in paired()]}
    if len(args) == 3 and args[0] == "send" and DEVICE_ID.fullmatch(args[1]):
        source = local_file(args[2])
        if args[1] not in paired():
            raise ValueError("device is offline")
        run("kdeconnect-cli", "--device", args[1], "--share", os.fspath(source))
        return {"sent": True}
    raise ValueError("invalid arguments")


if __name__ == "__main__":
    try:
        print(json.dumps(dispatch(sys.argv[1:])))
    except FileNotFoundError:
        print('{"error":"connectMissing"}')
    except (OSError, ValueError, subprocess.SubprocessError):
        print('{"error":"failedPhone"}')
