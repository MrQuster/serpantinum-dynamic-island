"""On-demand model choices. Only model identifiers and display names reach QML."""

import http.client
import json
import os
from pathlib import Path
import selectors
import signal
import stat
import subprocess
import sys
import tempfile
import time

from activity import BINARIES, locate
from assistant import MODEL
from adapters import describe

MAX_BYTES = 4 * 1024 * 1024
MAX_ROWS = 256
AGY_TIMEOUT = 4
# Documented CLI shortcuts. The UI supplies a separate default row.
ALIASES = {
    "claude": (("opus", "Claude Opus"), ("sonnet", "Claude Sonnet"), ("haiku", "Claude Haiku")),
    "gemini": (("pro", "Gemini Pro"), ("flash", "Gemini Flash"), ("flash-lite", "Gemini Flash-Lite")),
    # agentapi new-conversation --help uses an underscore, unlike Gemini.
    "antigravity": (("pro", "Pro"), ("flash", "Flash"), ("flash_lite", "Flash Lite")),
}


def directory(variable, fallback):
    path = Path(os.environ.get(variable, ""))
    return path if path.is_absolute() else fallback


def cache(path):
    # A FIFO, symlink or oversized file is not a usable model catalog.
    fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK | os.O_NOFOLLOW)
    with os.fdopen(fd, "rb") as stream:
        meta = os.fstat(fd)
        if not stat.S_ISREG(meta.st_mode) or meta.st_size > MAX_BYTES:
            return {}
        data = stream.read(MAX_BYTES + 1)
    obj = json.loads(data) if len(data) <= MAX_BYTES else None
    return obj if isinstance(obj, dict) else {}


def entries(data, field):
    items = data.get(field)
    if isinstance(items, list):
        for item in items:
            if isinstance(item, dict):
                yield item


def codex():
    home = directory("CODEX_HOME", Path.home() / ".codex")
    for entry in entries(cache(home / "models_cache.json"), "models"):
        if entry.get("visibility") == "list":
            yield entry.get("slug"), entry.get("display_name")


def opencode():
    # OpenCode's local model picker state contains favorite/recent pairs.
    # The global provider directory includes services unavailable to this user.
    state = directory("XDG_STATE_HOME", Path.home() / ".local/state")
    data = cache(state / "opencode/model.json")
    for key in ("favorite", "recent"):
        for item in entries(data, key):
            provider, model = item.get("providerID"), item.get("modelID")
            if (isinstance(provider, str) and MODEL.fullmatch(provider) and "/" not in provider
                    and isinstance(model, str) and MODEL.fullmatch(model)):
                yield provider + "/" + model, model + " · " + provider


def list_output(command, env, timeout, cwd=None):
    """Discard diagnostics and partial listings on error, timeout or overflow."""
    with subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL, env=env, cwd=cwd) as proc:
        deadline = time.monotonic() + timeout
        data = bytearray()
        try:
            with selectors.DefaultSelector() as selector:
                selector.register(proc.stdout, selectors.EVENT_READ)
                while len(data) <= MAX_BYTES:
                    remaining = deadline - time.monotonic()
                    if remaining <= 0 or not selector.select(remaining):
                        return ""
                    block = os.read(proc.stdout.fileno(), min(16384, MAX_BYTES + 1 - len(data)))
                    if not block:
                        break
                    data.extend(block)
            if len(data) > MAX_BYTES or proc.wait(timeout=max(0, deadline - time.monotonic())):
                return ""
        finally:
            if proc.poll() is None:
                proc.kill()
    return data.decode("utf-8")


def agy_models(exe):
    # Unlike legacy agentapi, agy has a model catalog which may require network
    # permission. Only the model picker requests it, never the activity monitor.
    env = dict(os.environ, TERM="dumb", NO_COLOR="1")
    with tempfile.TemporaryDirectory(prefix="island-models-") as cwd:
        output = list_output([exe, "models"], env, AGY_TIMEOUT, cwd)
    for line in output.splitlines():
        fields = line.split("\t")
        if len(fields) != 2:
            continue
        slug, title = fields
        if title.strip() and title.isprintable() and slug.lower() not in ("id", "model_id"):
            yield slug, title


def ollama_list(exe):
    env = {"PATH": os.environ.get("PATH", os.defpath), "HOME": "/nonexistent",
           "OLLAMA_HOST": "127.0.0.1:11434", "OLLAMA_NO_CLOUD": "1", "NO_PROXY": "*"}
    output = list_output([exe, "list"], env, 2)
    names = set()
    for line in output.splitlines()[1:]:
        fields = line.split()
        if len(fields) >= 3 and fields[2] != "-":
            names.add(fields[0])
    return names


def ollama(exe):
    names = ollama_list(exe)
    if not names:
        return
    # A local alias can point to a remote model without a cloud suffix.
    # Use only installed metadata. http.client never follows redirects.
    connection = http.client.HTTPConnection("127.0.0.1", 11434, timeout=1.5)
    try:
        connection.request("GET", "/api/tags")
        reply = connection.getresponse()
        if reply.status != 200:
            return
        raw = reply.read(MAX_BYTES + 1)
    finally:
        connection.close()
    if len(raw) > MAX_BYTES:
        return
    data = json.loads(raw)
    for item in entries(data if isinstance(data, dict) else {}, "models"):
        name = item.get("name")
        if (isinstance(name, str) and name in names and not item.get("remote_host")
                and not item.get("remote_model") and not name.lower().endswith(("-cloud", ":cloud"))):
            yield name, name


def cli_models(exe, kind):
    args = {"opencode":["models"],"cursor":["--list-models"],"aider":["--list-models","/","--no-check-update","--no-analytics"]}[kind]
    with tempfile.TemporaryDirectory(prefix="island-catalog-") as cwd:
        output = list_output([exe,*args],dict(os.environ,NO_COLOR="1",TERM="dumb"),6,cwd)
    for line in output.splitlines():
        line = line.strip().removeprefix("- ").strip()
        if not line:
            continue
        slug = line.split()[0]
        if kind == "cursor":
            if " - " not in line and " – " not in line:
                continue
        elif "/" not in slug or len(line.split())!=1:
            continue
        if MODEL.fullmatch(slug):
            yield slug, slug


def catalog(provider, refresh=False):
    unavailable = {"models": [], "source": "unavailable"}
    if provider not in BINARIES:
        return unavailable
    exe = locate(provider)
    if not exe:
        return {"models": [], "source": "missing"}
    kind = describe(provider,exe)["catalog"]
    if kind in ("cursor", "aider") or (kind=="opencode" and refresh):
        source, pairs = "live", cli_models(exe,kind)
    elif provider == "antigravity" and Path(exe).name == "agy":
        source, pairs = "agy", agy_models(exe)
    elif provider == "antigravity" and Path(exe).name != "agentapi":
        return unavailable
    elif provider in ALIASES:
        source, pairs = "aliases", ALIASES[provider]
    elif provider == "codex":
        source, pairs = "catalog", codex()
    elif provider == "opencode":
        source, pairs = "catalog", opencode()
    elif provider == "ollama":
        source, pairs = "installed", ollama(exe)
    else:
        return unavailable
    rows = {}
    try:
        for slug, title in pairs:
            if not isinstance(slug, str) or not MODEL.fullmatch(slug) or slug in rows:
                continue
            if not isinstance(title, str) or not title.strip() or not title.isprintable() or len(title) > 160:
                title = slug
            rows[slug] = {"id": slug, "label": title.strip()}
            if len(rows) >= MAX_ROWS:
                break
    except (OSError, ValueError, RecursionError, subprocess.SubprocessError, http.client.HTTPException):
        return unavailable
    return {"models": list(rows.values()), "source": source} if rows else unavailable


def interrupted(*_):
    # Unwind list_output and terminate its child before leaving.
    raise SystemExit(143)


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, interrupted)
    print(json.dumps(catalog(sys.argv[1] if len(sys.argv)>=2 else "", sys.argv[2:]==["refresh"])))
