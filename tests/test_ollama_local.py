"""Synthetic in-memory transport only; never contact a real Ollama daemon."""
import io
import json
import unittest
from unittest.mock import patch
import ollama_local
import assistant


class FakeConnection:
    def __init__(self, requests, fixtures):
        self.requests, self.fixtures = requests, fixtures
    def request(self, method, path, data, headers):
        self.requests.append((path,json.loads(data)))
    def getresponse(self):
        status, value = self.fixtures.pop(0)
        result=io.BytesIO(value.encode());result.status=status
        return result
    def close(self):
        pass


class LocalOllama(unittest.TestCase):
    def run_fixture(self, models, fixtures, prompt="SYNTHETIC"):
        return ollama_local.local_chat(models,prompt,self.frames.append,
            lambda:FakeConnection(self.requests,fixtures))
    def setUp(self):
        self.frames,self.requests=[],[]
    def test_alias_refused_before_sending_text(self):
        with self.assertRaisesRegex(ollama_local.LocalError,"model"):
            self.run_fixture(["ordinary:latest"],[(200,'{"details":{"format":"gguf"},"remote_host":"remote.invalid","remote_model":"cloud"}')])
        self.assertEqual(self.requests,[("/api/show",{"model":"ordinary:latest:local"})])
    def test_no_model_pull_after_removal(self):
        with self.assertRaisesRegex(ollama_local.LocalError,"model"):
            self.run_fixture(["available"],[(200,'{"details":{"format":"gguf"}}'),(404,'{}')])
        self.assertEqual([x[0] for x in self.requests],["/api/show","/api/generate"])
    def test_skips_alias_filters_thinking_and_streams_utf8(self):
        self.run_fixture(["alias","on-disk"],[(200,'{"remote_host":"x","details":{"format":"gguf"}}'),
            (200,'{"details":{"format":"gguf"}}'),
            (200,'{"thinking":"do not show","response":"при","done":false}\n{"response":"вет","done":true}')])
        self.assertEqual(self.frames,[{"type":"text","text":"при"},{"type":"text","text":"вет"}])
        self.assertEqual(self.requests[-1][1]["model"],"on-disk:latest:local")
    def test_incomplete_stream_not_success(self):
        with self.assertRaisesRegex(ollama_local.LocalError,"failed"):
            self.run_fixture(["on-disk"],[(200,'{"details":{"format":"gguf"}}'),(200,'{"response":"partial","done":false}')])
    def test_fixed_loopback_no_redirects(self):
        with patch("http.client.HTTPConnection") as connection:
            connection.return_value.getresponse.return_value.status=307
            with self.assertRaisesRegex(ollama_local.LocalError,"ollamaOffline"):
                ollama_local.local_chat(["on-disk"],"private")
            connection.assert_called_once_with("127.0.0.1",11434,timeout=240)
            self.assertEqual(connection.return_value.request.call_count,1)
