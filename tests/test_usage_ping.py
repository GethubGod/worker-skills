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
        usage = lambda: {"reset": self.read()}
        for target, value in {
            "STATE_DIR": tmp.name,
            "STATE": os.path.join(tmp.name, "state.json"),
            "LOG": os.path.join(tmp.name, "log"),
            "PROVIDERS": {"codex": (self.ping, usage)},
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
        self.assertEqual(up.load_json(up.STATE)["codex"]["next"], NOON + 2 * HOUR + up.GRACE)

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

    def test_unreadable_usage_still_pings(self):
        self.read.side_effect = up.PingError("no answer")
        self.assertEqual(self.tick(), 0)
        self.ping.assert_called_once()

    def test_failure_keeps_the_open_window(self):
        self.read.return_value = NOON + 2 * HOUR
        self.tick()
        self.ping.side_effect = up.PingError("offline")
        self.tick(force=True)
        self.assertEqual(up.load_json(up.STATE)["codex"]["reset"], NOON + 2 * HOUR)

    def test_force_ignores_open_window(self):
        self.read.return_value = NOON + 2 * HOUR
        self.tick(force=True)
        self.ping.assert_called_once()


class NextRunTest(unittest.TestCase):
    def at(self, now, **due):
        state = {name: {"next": stamp} for name, stamp in due.items()}
        return up.next_run(state, ["claude", "codex"], now, 6, 24)

    def test_earliest_window_rounded_up_to_the_minute(self):
        when = self.at(NOON, claude=NOON + HOUR + 9, codex=NOON + 2 * HOUR)
        self.assertEqual(when, datetime(2026, 12, 16, 13, 1))

    def test_overdue_or_unknown_runs_next_minute(self):
        self.assertEqual(self.at(NOON, claude=NOON - HOUR, codex=NOON + HOUR), datetime(2026, 12, 16, 12, 1))
        self.assertEqual(self.at(NOON, claude=NOON + HOUR), datetime(2026, 12, 16, 12, 1))

    def test_quiet_hours_wait_for_start(self):
        late = datetime(2026, 12, 31, 21, 0).timestamp()
        self.assertEqual(self.at(late, claude=late + 5 * HOUR, codex=late + 5 * HOUR), datetime(2027, 1, 1, 6, 0))
        when = up.next_run({"codex": {"next": NOON + 11 * HOUR}}, ["codex"], NOON, 7, 22)
        self.assertEqual(when, datetime(2026, 12, 17, 7, 0))


class ParseTest(unittest.TestCase):
    def test_codex_unused_window_counts_as_closed(self):
        def limits(reset):
            return {"primary": {"windowDurationMins": 300, "resetsAt": reset}}

        self.assertIsNone(up.codex_usage(limits(NOON + 5 * HOUR), NOON)["reset"])
        self.assertEqual(up.codex_usage(limits(NOON + HOUR), NOON)["reset"], NOON + HOUR)

    def test_codex_plan_without_five_hour_window(self):
        with self.assertRaises(up.PingError):
            up.codex_usage({"primary": {"windowDurationMins": 10080, "resetsAt": NOON}}, NOON)

    def test_claude_reset_and_error(self):
        event = '{"type":"rate_limit_event","rate_limit_info":{"unifiedWindows":{"five_hour":{"resetsAt":42}}}}\n'
        with mock.patch.object(up, "run", return_value=(0, event + '{"type":"result"}', "")):
            self.assertEqual(up.ping_claude(), 42)
        with mock.patch.object(up, "run", return_value=(0, event + '{"type":"result","is_error":true}', "")):
            with self.assertRaises(up.PingError):
                up.ping_claude()

    def test_gemini_reads_its_own_bucket(self):
        self.assertEqual(self.gemini(0.998), 1797459427)

    def test_gemini_unused_window_counts_as_closed(self):
        self.assertIsNone(self.gemini(1))

    def gemini(self, remaining):
        out = ('{"command":{"data":{"groups":[{"buckets":[{"id":"3p-5h"},{"id":"gemini-5h",'
               '"reset_time":"2026-12-16T22:17:07Z","remaining_fraction":%s}]}]}}}' % remaining)
        with mock.patch.object(up, "checked", return_value=out):
            return up.usage_gemini()["reset"]

    def test_claude_usage_text(self):
        now = datetime(2026, 12, 30, 17, 0)
        text = ("Current session: 2% used \u00b7 3h 24m of 5h \u00b7 resets Dec 30 at 7:30pm (America/Los_Angeles)\n"
                "Current week (all models): 39% used \u00b7 resets Jan 2 at 6am (America/Los_Angeles)")
        self.assertEqual(up.claude_line(text, "Current session", now), (2, datetime(2026, 12, 30, 19, 30).timestamp()))
        self.assertEqual(up.claude_line(text, "Current week (all models)", now), (39, datetime(2027, 1, 2, 6).timestamp()))
        self.assertEqual(up.claude_line("Current session: 0% used", "Current session", now), (0, None))
        self.assertEqual(up.claude_line("something new", "Current session", now), (None, None))

    def test_wake_hour(self):
        text = "Repeating power events:\n  wakepoweron at 6:01AM every day\nScheduled power events:\n [0] wake at 12/16/2026"
        self.assertEqual(up.parse_wake(text), 6)
        self.assertIsNone(up.parse_wake("Scheduled power events:\n [0]  wake at 12/16/2026 11:13:00"))


if __name__ == "__main__":
    unittest.main()
