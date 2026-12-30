"""Offline lifecycle, identity and privacy tests with disposable local databases."""
import fcntl
import json
from pathlib import Path
import sqlite3
import tempfile
import unittest
from unittest.mock import patch

import activity
import task_history as history


FIRST = "12345678-aaaa-bbbb-cccc-000000000001"
SECOND = "12345678-aaaa-bbbb-cccc-000000000002"
NOW = 1820000000


def field(tag, data):
    assert len(data) < 128
    key = tag * 8 + 2
    return (bytes([key]) if key < 128 else bytes([key % 128 + 128, key // 128])) + bytes([len(data)]) + data


def step(kind, child):
    return bytes([8, kind]) + field(kind+5, child)


class TaskSessions(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        for ctx in (patch.object(history, "client_root", return_value=self.root),
                    patch.object(activity, "client_root", return_value=self.root)):
            ctx.start()
            self.addCleanup(ctx.stop)

    def database(self, file):
        db = sqlite3.connect(self.root/file)
        self.addCleanup(db.close)
        return db

    def summaries(self):
        (self.root/"presence").mkdir()
        (self.root/"conversations").mkdir()
        db = self.database("conversation_summaries.db")
        db.execute("CREATE TABLE conversation_summaries(conversation_id,status,killed,last_modified_time)")
        for key in (FIRST, SECOND):
            db.execute("INSERT INTO conversation_summaries VALUES(?, 'CASCADE_RUN_STATUS_RUNNING',0,datetime(?,'unixepoch'))",
                       (key, NOW-90))
        db.commit()
        return db

    def lock(self, sid):
        handle = (self.root/"presence"/(sid+".lock")).open("wb")
        self.addCleanup(handle.close)
        fcntl.flock(handle, fcntl.LOCK_EX)
        return handle

    def test_real_flock_two_jobs_stop_restart_and_stale_state(self):
        db = self.summaries()
        def active():
            return {key for key, in activity.antigravity_sessions(self.root, NOW)}
        a = self.lock(FIRST)
        self.assertEqual(active(), {FIRST})
        b = self.lock(SECOND)
        self.assertEqual(active(), {FIRST, SECOND})
        a.close()
        self.assertEqual(active(), {SECOND})
        for state in ("IDLE","CANCELING","UNSPECIFIED","ERROR"):
            db.execute("UPDATE conversation_summaries SET status=?", ("CASCADE_RUN_STATUS_"+state,))
            db.commit()
            self.assertFalse(active())
        db.execute("UPDATE conversation_summaries SET status='CASCADE_RUN_STATUS_BUSY'")
        db.commit()
        self.assertEqual(active(), {SECOND})
        self.assertFalse(activity.antigravity_sessions(self.root, NOW+43200))
        db.execute("UPDATE conversation_summaries SET killed=1")
        db.commit()
        self.assertFalse(active())
        b.close()

    def test_unsupported_schema_and_timestamp_never_animate(self):
        (self.root/"conversation_summaries.db").write_bytes(b"unavailable")
        self.assertFalse(activity.antigravity_sessions(self.root, NOW))
        self.assertFalse(activity.opencode_sessions(self.root, NOW))
        self.assertFalse(activity.codex_sessions(self.root, NOW))
        with patch.object(activity, "running", side_effect=AssertionError):
            activity.providers(False)

    def test_desktop_only_separate_chat_availability(self):
        self.summaries()
        self.lock(FIRST)
        with (patch.object(activity,"running",return_value={"antigravity"}),
              patch.object(activity,"locate",side_effect=lambda k:"/bin/antigravity" if k=="antigravity" else None),
              patch.object(activity.time,"time",return_value=NOW)):
            item = activity.providers()["antigravity"]
            self.assertEqual((item["state"],item["activity"],item["sessions"]),("noChat","busy",[FIRST]))
            self.assertFalse(item["available"])
            self.assertNotIn("sessions",activity.providers(False)["antigravity"])

    def test_antigravity_only_explicit_user_and_visible_reply(self):
        self.summaries()
        db = self.database("conversations/"+FIRST+".db")
        db.execute("CREATE TABLE steps(idx INTEGER PRIMARY KEY,step_type,step_format,status,step_payload)")
        db.executemany("INSERT INTO steps VALUES(?,?,0,?,?)",[
            (0, 14, 3, step(14, field(3,field(1,b"question")) + field(12,b"configuration"))),
            (1, 132, 2, b"tool"),
            (2, 15, 8, step(15, field(3,b"private")+field(7,b"call")+field(1,b"answer")))])
        db.commit()
        result = history.snapshot("antigravity", FIRST)
        self.assertEqual(result["rows"],[{"role":"user","text":"question"},{"role":"assistant","text":"answer"}])
        self.assertIsNone(result["final"])
        db.execute("UPDATE steps SET step_payload=?,status=3 WHERE idx=2",(step(15,field(8,b"edited")),))
        db.commit()
        db2 = self.database("conversation_summaries.db")
        db2.execute("UPDATE conversation_summaries SET status='CASCADE_RUN_STATUS_IDLE'")
        db2.commit()
        self.assertEqual(history.snapshot("antigravity",FIRST)["rows"][-1]["text"],"edited")
        self.assertEqual(history.snapshot("antigravity",FIRST)["final"],"complete")
        db.execute("UPDATE steps SET status=7 WHERE idx=2")
        db.commit()
        self.assertEqual(history.snapshot("antigravity",FIRST)["final"],"taskError")
        with self.assertRaises(OSError):
            history.snapshot("antigravity",SECOND)

    def test_codex_readonly_user_text_agent_text_and_updates(self):
        db = self.database("thread_history_1.sqlite")
        db.execute("CREATE TABLE thread_turns(thread_id,status,started_at,completed_at,rollout_ordinal)")
        db.execute("CREATE TABLE thread_items(thread_id,item_type,item_json,rollout_ordinal)")
        for sid in (FIRST, SECOND):
            db.execute("INSERT INTO thread_turns VALUES(?, 'inProgress', ?,NULL,1)",(sid,NOW))
        for i,(sid,kind,data) in enumerate([
            (FIRST,"userMessage",dict(content=[dict(type="text",text="yes"),dict(type="image",text="no")])),
            (FIRST,"agentMessage",dict(text="part")),
            (FIRST,"reasoning",dict(text="no")),
            (SECOND,"agentMessage",dict(text="no"))]):
            db.execute("INSERT INTO thread_items VALUES(?,?,?,?)",(sid,kind,json.dumps(dict(type=kind,**data)),i))
        db.commit()
        self.assertEqual(len(activity.codex_sessions(self.root,NOW)),2)
        self.assertEqual([r["text"] for r in history.snapshot("codex",FIRST)["rows"]],["yes","part"])
        db.execute("UPDATE thread_turns SET status='interrupted' WHERE thread_id=?",(FIRST,))
        db.commit()
        self.assertEqual(activity.codex_sessions(self.root,NOW),[(SECOND,)])
        self.assertEqual(history.snapshot("codex",FIRST)["final"],"ai_stopped")

    def test_opencode_double_scoped_text_parts(self):
        key = "ses_" + "9" * 12
        db = self.database("opencode.db")
        db.execute("CREATE TABLE session_v2(id,time_busy,time_idle,time_archived,time_suspended,idle_outcome)")
        db.execute("CREATE TABLE session_message(id,session_id,type,seq)")
        db.execute("CREATE TABLE session_part(message_id,session_id,type,ordinal,data)")
        db.execute("INSERT INTO session_v2 VALUES(?,?,NULL,NULL,NULL,NULL)",(key,NOW*1000))
        db.execute("INSERT INTO session_message VALUES(1,?,'assistant',1)",(key,))
        for i,(sid,t) in enumerate([(key,"text"),(key,"tool"),("other","text")]):
            db.execute("INSERT INTO session_part VALUES(1,?,?,?,?)",(sid,t,i,json.dumps({"text":str(i)})))
        db.commit()
        self.assertEqual(activity.opencode_sessions(self.root,NOW),[(key,)])
        self.assertEqual(history.snapshot("opencode",key)["rows"],[{"role":"assistant","text":"0"}])
        db.execute("UPDATE session_v2 SET time_idle=time_busy+1,idle_outcome='failed'")
        db.commit()
        self.assertFalse(activity.opencode_sessions(self.root,NOW))
        self.assertEqual(history.snapshot("opencode",key)["final"],"taskError")

    def test_claude_pid_reuse_idle_and_exact_session(self):
        proc = self.root/"proc"/"42"
        proc.mkdir(parents=True)
        (proc/"comm").write_text("claude")
        (proc/"stat").write_text("42 (claude) "+"0 "*19+"123")
        folder = self.root/"sessions"
        folder.mkdir()
        path = folder/"42.json"
        for start,status in [("123","busy"),("123","waiting"),("123","idle"),("122","busy")]:
            path.write_text(json.dumps(dict(pid=42,procStart=start,sessionId=FIRST,status=status,statusUpdatedAt=NOW*1000)))
            self.assertEqual(bool(activity.claude_sessions(self.root,NOW,proc.parent)),start=="123" and status=="busy")
        project = self.root/"projects"/"test"
        project.mkdir(parents=True)
        log = project/(FIRST+".jsonl")
        log.write_text("\n".join(json.dumps(dict(type="user",sessionId=sid,message=dict(role="user",content=text)))
                                 for sid,text in [(FIRST,"yes"),(SECOND,"no")]))
        self.assertEqual(history.snapshot("claude", FIRST)["rows"],[{"role":"user","text":"yes"}])
        (project.parent/"duplicate").mkdir()
        (project.parent/"duplicate"/log.name).write_bytes(log.read_bytes())
        with self.assertRaises(ValueError):
            history.snapshot("claude", FIRST)

    def test_no_arbitrary_paths_or_fallback(self):
        for key,sid in [("unknown",FIRST),("codex","../"),("antigravity",FIRST+"/.."),("claude","*"),("opencode",FIRST)]:
            with self.assertRaises(ValueError):
                history.snapshot(key,sid)
        (self.root/"thread_history_1.sqlite").symlink_to(self.root/"other")
        with self.assertRaises(ValueError):
            history.snapshot("codex",FIRST)

    def test_gemini_header_identity_rewind_and_recent_only(self):
        folder = self.root/"project/chats"
        folder.mkdir(parents=True)
        log = folder/("session-today-"+FIRST[:8]+".jsonl")
        with log.open("w") as f:
            for row in [dict(sessionId=FIRST,startTime="now"),dict(id=1,type="user",content="yes"),
                        dict(id=2,type="gemini",content="discard"),{"$rewindTo":2},
                        dict(id=3,type="gemini",content=[{"thought":True,"text":"no"},{"text":"ok"}])]:
                print(json.dumps(row),file=f)
        with patch.object(activity,"running",return_value={"gemini"}), patch.object(activity,"locate",return_value="/bin/gemini"):
            item=activity.providers()["gemini"]
            self.assertEqual((item["state"],item["sessions"]),("recent",[FIRST]))
        self.assertEqual([r["text"] for r in history.snapshot("gemini",FIRST)["rows"]],["yes","ok"])
        with self.assertRaises(ValueError):
            history.snapshot("gemini",SECOND)
        with log.open("a") as f:
            print(json.dumps({"$set":{"sessionId":SECOND}}),file=f)
        with self.assertRaises(ValueError):
            history.snapshot("gemini",FIRST)
