"""Synthetic streams/clients only. No auth, provider account, or provider URL."""
import contextlib
import io
import json
import os
import signal
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

import activity
import assistant


class ReviewedBridge(unittest.TestCase):
    def run_bridge(self, provider, program, **extra):
        with tempfile.TemporaryDirectory() as tmp:
            exe = Path(tmp, "agentapi" if provider == "antigravity" else provider)
            exe.write_text("#!" + sys.executable + "\n" + program, encoding="utf-8")
            exe.chmod(0o700)
            return subprocess.run([sys.executable, "-B", assistant.__file__, "chat"],
                input=json.dumps(dict(provider=provider, prompt="synthetic only", **extra)),
                text=True,capture_output=True,timeout=6,
                env={"HOME":tmp,"PATH":tmp,"LANG":"C.UTF-8","ANTIGRAVITY_LS_ADDRESS":"synthetic"})

    def test_supported_synthetic_cli_contracts(self):
        # Requiring the actual argv in each process catches misplaced flags;
        # "fixture v1" is not, and must never be reported as, a vendor version.
        variants = {
            "codex": (["exec","--json","--ephemeral","--skip-git-repo-check","--ignore-user-config",
                "--no-read-memories","--no-subagents","--sandbox","read-only","--web-search","disabled",
                "--disable","shell_tool","--disable","plugins","--model","fixture-v1","-"],
                [{"type":"item.completed","item":{"type":"agent_message","text":"ok"}},
                 {"type":"turn.completed"}]),
            "claude": (["--print","--output-format","stream-json","--verbose","--include-partial-messages",
                "--restricted","--tools","","--strict-mcp-config","--disable-slash-commands",
                "--no-session-persistence","--model","fixture-v1"],
                [{"type":"result","subtype":"success","is_error":False,"result":"ok"}]),
            "opencode": (["run","--standalone","--archived","--format","json","--model","fixture-v1"],
                [{"type":"text","part":{"text":"ok"}},{"type":"step_finish","part":{"reason":"stop"}}]),
            "gemini": (["--output-format","stream-json","--approval-mode","plan","--model","fixture-v1",
                "--prompt","Respond to the chat provided on stdin."],
                [{"type":"message","role":"assistant","content":"ok","delta":True},
                 {"type":"result","status":"success"}]),
        }
        for name,(flags,events) in variants.items():
            with self.subTest(adapter=name):
                program = ("import sys,json; assert sys.argv[1:]=="+repr(flags)
                    +"; assert 'synthetic only' in sys.stdin.read(); print(*map(json.dumps,"+repr(events)+"),sep='\\n')")
                result = self.run_bridge(name,program,model="fixture-v1")
                self.assertEqual(result.returncode,0,result.stdout)
                self.assertIn('"done"',result.stdout)
                self.assertNotIn("synthetic only",result.stdout+result.stderr)

    def test_clean_exit_without_terminal_frame_is_incomplete(self):
        partial = {
            "codex": {"type":"item.completed","item":{"type":"agent_message","text":"partial"}},
            "claude": {"type":"stream_event","event":{"delta":{"type":"text_delta","text":"partial"}}},
            "opencode": {"type":"text","part":{"text":"partial"}},
            "gemini": {"type":"message","role":"assistant","content":"partial","delta":True},
        }
        for name, event in partial.items():
            with self.subTest(provider=name):
                result = self.run_bridge(name, "print(" + repr(json.dumps(event)) + ")", requestId=19)
                frames = [json.loads(line) for line in result.stdout.splitlines()]
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(frames[0]["text"], "partial")
                self.assertEqual(frames[-1], {"event":"error", "code":"failed", "requestId":19})
                self.assertNotIn("done", [item["event"] for item in frames])

    def test_invalid_end_and_late_text_are_not_success(self):
        text = {"type":"message","role":"assistant","content":"partial","delta":True}
        done = {"type":"result","status":"success"}
        cases = [
            ("gemini", [text, {"type":"result"}]),
            ("gemini", [text, done, text]),
            ("gemini", [text, dict(text, content=["broken"]), done]),
            ("claude", [{"type":"result","subtype":"error_max_turns","result":"partial"}]),
            ("claude", [{"type":"result","subtype":"success","is_error":True,"result":"partial"}]),
            ("opencode", [{"type":"text","part":{"text":"partial"}},
                          {"type":"step_finish","part":{"reason":"length"}}]),
            ("opencode", [{"type":"text","part":{"text":"partial"}},
                          {"type":"step_finish","part":{"reason":"tool-calls"}}]),
        ]
        for name, events in cases:
            with self.subTest(provider=name, events=events):
                wire = "\n".join(map(json.dumps, events))
                result = self.run_bridge(name, "print(" + repr(wire) + ")")
                self.assertNotEqual(result.returncode, 0)
                self.assertIn('"error"', result.stdout)
                self.assertNotIn('"done"', result.stdout)

    def test_opencode_tool_step_then_successful_answer(self):
        events = [{"type":"step_start"}, {"type":"step_finish","part":{"reason":"tool-calls"}},
                  {"type":"step_start"}, {"type":"text","part":{"text":"answer"}},
                  {"type":"step_finish","part":{"reason":"stop"}}]
        wire = "\n".join(map(json.dumps, events))
        result = self.run_bridge("opencode", "print(" + repr(wire) + ",end='')")
        self.assertEqual(result.returncode, 0)
        self.assertIn('"done"', result.stdout)

    def test_broken_utf8_in_answer_is_not_success(self):
        wire = (b'{"type":"message","role":"assistant","content":"partial\xff"}\n'
                b'{"type":"result","status":"success"}\n')
        result = self.run_bridge("gemini", "import sys; sys.stdout.buffer.write(" + repr(wire) + ")")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('"error"', result.stdout)
        self.assertNotIn('"done"', result.stdout)

    def test_partial_answer_then_error_is_not_done(self):
        result = self.run_bridge("gemini", """import json
for e in [{'type':'message','role':'assistant','content':'partial','delta':True},
          {'type':'result','status':'error','error':'unauthorized'}]: print(json.dumps(e))
""")
        self.assertNotEqual(result.returncode,0)
        self.assertIn('"auth"',result.stdout)
        self.assertNotIn('"done"',result.stdout)

    def test_incomplete_final_json_is_not_success(self):
        result = self.run_bridge("codex", """print('{"type":"item.completed","item":{"type":"agent_message","text":"partial"}}')
print('{"type":"turn.completed"',end='')
""")
        self.assertNotEqual(result.returncode,0)
        self.assertNotIn('"done"',result.stdout)

    def test_stop_removes_remaining_member_of_own_group(self):
        with tempfile.TemporaryDirectory() as tmp:
            marker = Path(tmp,"late")
            # Exit the owned group leader before cleanup. Its own helper ignores TERM.
            child = subprocess.Popen([sys.executable,"-B","-c",
                "import os,sys,time,signal; p=os.fork(); "
                "sys.exit(0) if p else None; signal.signal(signal.SIGTERM,signal.SIG_IGN); "
                "time.sleep(2); open(sys.argv[1],'w').close()",str(marker)],start_new_session=True)
            try:
                child.wait(timeout=3)
                assistant.stop_group(child)
                time.sleep(2.1)
                self.assertFalse(marker.exists())
            finally:
                try: os.killpg(child.pid,signal.SIGKILL)
                except ProcessLookupError: pass

    def test_request_tag_echoes_in_all_frames(self):
        result=self.run_bridge("opencode",'''print('{"type":"text","part":{"text":"hello"}}')
print('{"type":"step_finish","part":{"reason":"stop"}}')''',requestId=42)
        self.assertEqual(result.returncode,0)
        self.assertEqual([frame.get("requestId") for frame in map(json.loads,result.stdout.splitlines())],[42,42])

    def test_malformed_nested_record_safe(self):
        for provider,record in [("claude",{"type":"stream_event","event":["bad"]}),
                                ("opencode",{"type":"text","part":[1]})]:
            reply=assistant.Response(provider)
            with self.subTest(provider=provider):
                reply.line(json.dumps(record))
                self.assertEqual(reply.text,"")

    def test_no_cli_or_unsupported_option_fixed_error_only(self):
        result=self.run_bridge("claude","import sys; print('unknown option --restricted MARKER',file=sys.stderr);sys.exit(2)")
        self.assertNotEqual(result.returncode,0)
        self.assertIn('"version"',result.stdout)
        self.assertNotIn("MARKER",result.stdout+result.stderr)
        with patch.object(assistant,"locate",return_value=None):
            with self.assertRaisesRegex(assistant.RequestError,"missing"):
                assistant.options({"provider":"claude","prompt":"question"},".")

    def test_timeout_large_output_and_synthetic_handoff(self):
        for program,expected in [("import time;time.sleep(2)","timeout"),
                ("import json;print(json.dumps(dict(type='text',part=dict(text='x'*65000))))","longAnswer")]:
            with tempfile.TemporaryDirectory() as tmp:
                exe=Path(tmp,"opencode");exe.write_text("#!"+sys.executable+"\n"+program);exe.chmod(0o700)
                with (patch.object(assistant,"TIMEOUT",0.5),patch.object(assistant,"locate",return_value=str(exe)),
                      contextlib.redirect_stdout(io.StringIO()),self.assertRaisesRegex(assistant.RequestError,expected)):
                    assistant.chat({"provider":"opencode","prompt":"synthetic"})
        result=self.run_bridge("antigravity","import sys; assert 'synthetic only' in sys.argv[-1]",allowArgv=True)
        self.assertEqual(result.returncode,0)
        self.assertIn('"handoff"',result.stdout)
        self.assertNotIn('synthetic',result.stdout)

    def test_symlinked_metadata_folder_is_not_recent(self):
        import time
        with tempfile.TemporaryDirectory() as tmp:
            parent=Path(tmp); fake=parent/"fake"; fake.mkdir()
            others=parent/"other";others.mkdir()
            (others/"session.jsonl").touch()
            (fake/"linked").symlink_to(others,target_is_directory=True)
            self.assertFalse(activity.recent(fake,"*/*.jsonl",time.time()))

    def test_stdin_history_rejects_nul_or_surrogates(self):
        for prompt,history in [("ok",[{"role":"user","text":"x\0y"}]),("\udc80",[])]:
            with self.assertRaisesRegex(assistant.RequestError,"invalid"):
                assistant.validate(dict(provider="claude",prompt=prompt,history=history))
