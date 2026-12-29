"""No cloud accounts, external models, real keyring or CLI login needed."""
import contextlib
import io
import json
from http.server import BaseHTTPRequestHandler, HTTPServer
import os
from pathlib import Path
import secrets
import tempfile
import threading
import unittest
from unittest.mock import patch

import adapters
import api_bridge as api
import assistant


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def do_GET(self):
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        self.server.calls.append((self.path, self.headers, body))
        code, fmt, payload = self.server.queue.pop(0)
        self.send_response(code)
        self.send_header("Content-Type", fmt)
        if code == 302:
            self.send_header("Location", "/different-host")
        self.end_headers()
        self.wfile.write(payload.encode())

    do_POST = do_GET


class Api(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.http = HTTPServer(("127.0.0.1", 0), Handler)
        cls.url = "http://127.0.0.1:%d" % cls.http.server_port
        cls.worker = threading.Thread(target=cls.http.serve_forever, daemon=True)
        cls.worker.start()

    @classmethod
    def tearDownClass(cls):
        cls.http.shutdown()
        cls.http.server_close()
        cls.worker.join()

    def setUp(self):
        self.http.calls = []
        self.http.queue = []
        self.secret = secrets.token_hex(17)
        self.lookup = patch.object(api, "vault", return_value=self.secret)
        self.vault = self.lookup.start()
        self.addCleanup(self.lookup.stop)

    def config(self, service):
        data = api.manage(dict(op="save", key=self.secret,
                               connection=dict(service=service, base=self.url)))
        self.assertNotIn(self.secret, json.dumps(data))
        return data["connection"]

    def reply(self, data, status=200):
        self.http.queue.append((status,"application/json",json.dumps(data)))

    def stream(self, *chunks, native=False):
        fmt = "application/x-ndjson" if native else "text/event-stream"
        self.http.queue.append((200, fmt, "".join(("" if native else "data: ")+json.dumps(c)+"\n\n" for c in chunks)))

    def test_registry_no_automatic_requests(self):
        presets = {row["id"] for row in api.templates()}
        self.assertTrue(set("openai gemini anthropic openrouter deepseek mistral groq xai together fireworks cerebras nvidia perplexity lmstudio ollama".split()) <= presets)
        for service in presets:
            cfg = self.config(service)
            self.assertEqual(api.connection(cfg),cfg)
            api.manage(dict(op="delete",connection=cfg))
        self.assertFalse(self.http.calls)

    def test_protocols(self):
        for name, header, listing, chat, path in [
            ("custom","Authorization",{"data":[{"id":"demo","capabilities":[]}]},
             {"choices":[{"delta":{"content":"OK"},"finish_reason":"stop"}]}, "/chat/completions"),
            ("messages","x-api-key",{"data":[{"id":"demo"}]},
             {"type":"content_block_delta","delta":{"type":"text_delta","text":"OK"}}, "/messages"),
            ("generate","x-goog-api-key",{"models":[{"name":"models/demo","supportedGenerationMethods":["generateContent"]},{"name":"models/embedding"}]},
             {"candidates":[{"content":{"parts":[{"text":"OK"}]},"finishReason":"STOP"}]}, "/models/demo:streamGenerateContent?alt=sse"),
            ("native","Authorization",{"models":[{"name":"demo"},{"name":"paid:cloud"}]},
             {"message":{"content":"OK"},"done":True}, "/api/chat")]:
            with self.subTest(service=name):
                cfg = self.config(name)
                self.reply(listing)
                self.assertEqual(api.manage(dict(op="models", connection=cfg))["models"],[dict(id="demo",label="demo")])
                self.assertEqual(self.http.calls[-1][0], "/api/tags" if name=="native" else "/models")
                if name=="native":
                    self.reply(listing)
                self.stream(chat, *([{"type":"message_stop"}] if name=="messages" else []), native=name=="native")
                out = io.StringIO()
                with contextlib.redirect_stdout(out):
                    assistant.chat(dict(provider=cfg["id"],model="demo",connection=cfg,prompt="test"))
                self.assertIn('"text": "OK"',out.getvalue())
                url, headers, payload = self.http.calls[-1]
                self.assertEqual(url,path)
                self.assertTrue(headers[header].endswith(self.secret))
                self.assertNotIn(self.secret,out.getvalue()+url+payload.decode())

    def test_rejected_keys_in_model_list_and_chat(self):
        for service, status, details in (
            ("custom", 401, {}),
            ("messages", 403, {}),
            ("generate", 400, {"details": [{"reason": "API_KEY_INVALID"}]}),
            ("custom", 200, {"code": "invalid_api_key"}),
        ):
            with self.subTest(service=service, status=status):
                cfg = self.config(service)
                output = io.StringIO()
                failure = {"error": dict(details, message=self.secret)}
                with contextlib.redirect_stdout(output), contextlib.redirect_stderr(output):
                    self.reply(failure, status)
                    with self.assertRaises(api.Failure) as listing:
                        api.manage(dict(op="models", connection=cfg))
                    self.reply(failure, status)
                    with self.assertRaises(assistant.RequestError) as answer:
                        assistant.chat(dict(provider=cfg["id"], model="demo", connection=cfg, prompt="test"))
                self.assertEqual(output.getvalue(), "")
                self.assertEqual(api.error_code(listing.exception), "apiAuth")
                self.assertEqual(str(answer.exception), "apiAuth")
        self.assertEqual(assistant.classify("not signed in"), "auth")

    def test_stream_key_rejection_and_model_error(self):
        client = api.Client(self.config("messages"))
        self.stream({"type": "error", "error": {"type": "authentication_error", "message": self.secret}})
        with self.assertRaisesRegex(api.Failure, "^apiAuth$"):
            client.chat("demo", [], "hi", lambda part: self.fail("unexpected output"))
        self.reply({"error": {"status": "INVALID_ARGUMENT"}}, 400)
        with self.assertRaisesRegex(api.Failure, "^model$"):
            client.models()

    def test_no_redirect_no_reflected_secret(self):
        c = api.Client(self.config("custom"))
        for status in (302,401,429,500):
            self.reply({"message":self.secret},status)
            with self.assertRaises(api.Failure) as err:
                c.models()
            self.assertNotIn(self.secret,str(err.exception))
        self.assertEqual(len(self.http.calls),4)
        self.reply({"data":[{"id":self.secret},{"id":"safe","display_name":self.secret}]})
        self.assertEqual(c.models(),[dict(id="safe",label="safe")])
        out = []
        self.stream(*[{"choices":[{"delta":{"content":part}}]} for part in (self.secret[:5],self.secret[5:])])
        with self.assertRaises(api.Failure):
            c.chat("demo",[],"hi",out.append)
        self.assertEqual(out,[])

    def test_pagination_and_filters(self):
        c = api.Client(self.config("generate"))
        self.reply({"nextPageToken":"abc/def"})
        self.reply({"models":[{"name":"models/chat","supportedGenerationMethods":["generateContent"]}]})
        self.assertEqual(c.models()[0]["id"],"chat")
        self.assertEqual(self.http.calls[-1][0],"/models?pageToken=abc%2Fdef")

    def test_no_access_escalation(self):
        cfg = self.config("custom")
        for mode in ("full","auto"):
            with self.assertRaises(assistant.RequestError):
                assistant.chat(dict(provider=cfg["id"],connection=cfg,model="demo",access=mode,confirmedFull=True,prompt="x"))
        self.assertFalse(self.http.calls)

    def test_bad_endpoints(self):
        for url in ("http://example.org","https://user:pass@site","https://site/../a",
                    "https://site?k=v","https://site/#frag","http://localhost.evil","file:///tmp"):
            with self.assertRaises(api.Failure):
                api.endpoint(url)

    def test_secret_scope_and_stdin(self):
        self.lookup.stop()
        cfg = self.config_without_secret()
        with patch.object(api.shutil, "which", return_value="/test/tool"), patch.object(api.subprocess,"run") as run:
            api.vault("store",cfg,self.secret)
            self.assertEqual(run.call_args.kwargs["input"],self.secret.encode())
            self.assertNotIn(self.secret,str(run.call_args.args))
            sig = run.call_args.args[0][-1]
            api.vault("clear",dict(cfg,base=cfg["base"]+"/other"))
            self.assertNotEqual(sig,run.call_args.args[0][-1])

    def config_without_secret(self):
        return api.connection(dict(service="custom",base=self.url),True)


class Detection(unittest.TestCase):
    def test_installed_only_and_no_side_effects(self):
        with tempfile.TemporaryDirectory() as cwd, patch.dict(os.environ,HOME=cwd,PATH=cwd):
            names = "codex cursor copilot aider ollama lms agent".split()
            with patch.dict(adapters.BINARIES, {k:tuple(s for s in v if "/" not in s) for k,v in adapters.BINARIES.items()}):
                for name in names+["gemini"]:
                    file = Path(cwd,name)
                    file.write_text("#!/bin/sh\nexit 1\n")
                    file.chmod(0o600 if name=="gemini" else 0o700)
                def discover():
                    out = io.StringIO()
                    with contextlib.redirect_stdout(out), patch("subprocess.Popen",side_effect=AssertionError):
                        assistant.monitor(False)
                    return json.loads(out.getvalue())["data"]
                data = discover()
                self.assertEqual(set(data),set("codex cursor copilot aider ollama lmstudio".split()))
                self.assertEqual(data["cursor"]["state"],"noChat")
                self.assertFalse(data["copilot"]["available"])
                self.assertFalse(data["aider"]["access"])
                Path(cwd,"cursor").unlink()
                self.assertNotIn("cursor",discover())
