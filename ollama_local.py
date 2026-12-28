"""Plain, local-only Ollama adapter; no proxy, credentials, redirects or model pull.

The outer request supervisor owns the absolute deadline and process group.
This worker only consults show metadata before sending any conversation text.
"""
import http.client
import json
import sys

MAX_RECORD = 2_000_000
LIMIT = 64000


class LocalError(Exception):
    pass


def output(record):
    print(json.dumps(record, ensure_ascii=False), flush=True)


def post(path, data, connection):
    connection.request("POST", path, json.dumps(data).encode(), {"Content-Type":"application/json"})
    reply = connection.getresponse()
    if reply.status != 200:
        raise LocalError("model" if reply.status == 404 else "ollamaOffline")
    return reply


def local_chat(models, prompt, notify=output, make_connection=None):
    if make_connection is None:
        make_connection = lambda: http.client.HTTPConnection("127.0.0.1",11434,timeout=240)
    selected = ""
    for name in models:
        # Explicit local source at BOTH endpoints also closes the race where
        # another program replaces the tag with a cloud alias after show.
        # Include a tag: old servers must reject rather than treat "local"
        # as an ordinary tag. Never downgrade to an unqualified request.
        tagged = name if ":" in name.rsplit("/", 1)[-1] else name + ":latest"
        local_ref = tagged + ":local"
        connection = make_connection()
        try:
            reply = post("/api/show", {"model":local_ref}, connection)
            raw = reply.read(MAX_RECORD + 1)
            if len(raw) > MAX_RECORD:
                raise LocalError("model")
            meta = json.loads(raw)
            details = meta.get("details") if isinstance(meta,dict) else None
            if (isinstance(details,dict) and details.get("format")
                    and not meta.get("remote_model") and not meta.get("remote_host")):
                selected = local_ref
                break
        except LocalError as error:
            if str(error) != "model":
                raise
        finally:
            connection.close()
    if not selected:
        raise LocalError("model")
    connection = make_connection()
    try:
        reply = post("/api/generate", {"model":selected,"prompt":prompt,"stream":True}, connection)
        length = 0
        while True:
            raw = reply.readline(MAX_RECORD + 1)
            if not raw or len(raw) > MAX_RECORD:
                raise LocalError("longAnswer" if raw else "failed")
            record = json.loads(raw)
            if not isinstance(record,dict) or record.get("error") or record.get("remote_host") or record.get("remote_model"):
                raise LocalError("failed")
            text = record.get("response","")
            if not isinstance(text,str):
                raise LocalError("failed")
            length += len(text)
            if length > LIMIT:
                raise LocalError("longAnswer")
            if text:
                notify({"type":"text","text":text})
            if record.get("done") is True:
                return
    finally:
        connection.close()


def main():
    try:
        # Worker stdin/argv originate only from the validated parent adapter.
        local_chat(sys.argv[1:], sys.stdin.read(150000))
        return 0
    except LocalError as error:
        code = str(error)
    except TimeoutError:
        code = "timeout"
    except (OSError,http.client.HTTPException):
        code = "ollamaOffline"
    except (ValueError,RecursionError):
        code = "failed"
    output({"type":"localError","code":code})
    return 1


if __name__ == "__main__":
    sys.exit(main())
