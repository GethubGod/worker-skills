"""Run with: /usr/bin/python3 -m unittest discover tests. Sends no messages."""

import importlib.machinery
import importlib.util
import os
import tempfile
import unittest
from datetime import datetime
from unittest import mock

SCRIPT = os.path.join(os.path.dirname(__file__), "..", "scripts", "usage-ping")
loader = importlib.machinery.SourceFileLoader("usage_ping", SCRIPT)
up = importlib.util.module_from_spec(importlib.util.spec_from_loader("usage_ping", loader))
loader.exec_module(up)

NOON = datetime(2026, 12, 16, 12, 0).timestamp()
HOUR = 3600


class TickTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.now = NOON
        self.ping = mock.Mock(return_value=None)
        self.read = mock.Mock(return_value=None)
        for target, value in {
            "STATE_DIR": tmp.name,
            "STATE": os.path.join(tmp.name, "state.json"),
            "LOG": os.path.join(tmp.name, "log"),
            "PROVIDERS": {"codex": (self.ping, self.read)},
        }.items():
            patch = mock.patch.object(up, target, value)
            patch.start()
            self.addCleanup(patch.stop)
        for patch in (mock.patch.object(up.time, "time", lambda: self.now), mock.patch("builtins.print")):
            patch.start()
            self.addCleanup(patch.stop)

    def tick(self, **kw):
        return up.tick(["codex"], 6, 24, **kw)

    def test_pings_once_per_window(self):
        self.read.side_effect = [None, NOON + 5 * HOUR, None, NOON + 11 * HOUR]
        self.tick()
        self.now = NOON + 5 * HOUR
        self.tick()  # inside the grace minute
        self.assertEqual(self.ping.call_count, 1)
        self.now += 5 * 60
        self.tick()
        self.assertEqual(self.ping.call_count, 2)

    def test_window_opened_by_own_use_is_not_pinged(self):
        self.read.return_value = NOON + 2 * HOUR
        self.tick()
        self.ping.assert_not_called()
        self.assertEqual(up.load_state()["codex"]["next"], NOON + 2 * HOUR + up.GRACE)

    def test_quiet_hours(self):
        self.now = datetime(2026, 12, 16, 5, 59).timestamp()
        self.tick()
        self.ping.assert_not_called()
        self.now += 60
        self.tick()
        self.ping.assert_called_once()

    def test_failure_is_reported_and_backs_off(self):
        self.ping.side_effect = up.PingError("limit reached")
        self.assertEqual(self.tick(), 1)
        self.now += 5 * 60
        self.tick()
        self.assertEqual(self.ping.call_count, 1)
        self.now += up.RETRY
        self.tick()
        self.assertEqual(self.ping.call_count, 2)

    def test_force_ignores_open_window(self):
        self.read.return_value = NOON + 2 * HOUR
        self.tick(force=True)
        self.ping.assert_called_once()


class ParseTest(unittest.TestCase):
    def test_codex_unused_window_counts_as_closed(self):
        def limits(reset):
            return {"primary": {"windowDurationMins": 300, "resetsAt": reset}}

        self.assertIsNone(up.codex_reset(limits(NOON + 5 * HOUR), NOON))
        self.assertEqual(up.codex_reset(limits(NOON + HOUR), NOON), NOON + HOUR)

    def test_codex_plan_without_five_hour_window(self):
        with self.assertRaises(up.PingError):
            up.codex_reset({"primary": {"windowDurationMins": 10080, "resetsAt": NOON}}, NOON)

    def test_claude_reset_and_error(self):
        event = '{"type":"rate_limit_event","rate_limit_info":{"unifiedWindows":{"five_hour":{"resetsAt":42}}}}\n'
        with mock.patch.object(up, "run", return_value=(0, event + '{"type":"result"}', "")):
            self.assertEqual(up.ping_claude(), 42)
        with mock.patch.object(up, "run", return_value=(0, event + '{"type":"result","is_error":true}', "")):
            with self.assertRaises(up.PingError):
                up.ping_claude()

    def test_gemini_reads_its_own_bucket(self):
        out = ('{"command":{"data":{"groups":[{"buckets":[{"id":"3p-5h"},'
               '{"id":"gemini-5h","reset_time":"2026-12-16T22:17:07Z"}]}]}}}')
        with mock.patch.object(up, "checked", return_value=out):
            self.assertEqual(up.read_gemini(), 1797459427)


if __name__ == "__main__":
    unittest.main()
