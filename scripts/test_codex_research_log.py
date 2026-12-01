"""Exercise the configured research-log hook entry points in isolated fixtures."""

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


HOOK_DIR = Path(__file__).resolve().parents[1] / ".codex" / "hooks"
SCRIPTS = {
    "UserPromptSubmit": "research_log.py",
    "Stop": "log-reminder.py",
    "PreCompact": "pre-compact.py",
    "SessionStart": "post-compact-restore.py",
}
EXIT = "2026-11-19_final_gy_exit.md"
AUDIT = "2026-10-24_industry_2002_audit.md"

# Use a fixture home without changing the shell home variables or live hook state.
LAUNCHER = """
import runpy
import sys
from pathlib import Path
script, fixture_home = (Path(value) for value in sys.argv[1:])
Path.home = classmethod(lambda cls: fixture_home)
sys.path.insert(0, str(script.parent))
runpy.run_path(str(script), run_name="__main__")
"""


class ResearchLogHooks(unittest.TestCase):
    def setUp(self):
        fixture = tempfile.TemporaryDirectory()
        self.addCleanup(fixture.cleanup)
        self.fixture = Path(fixture.name)
        self.home = self.fixture / "home"
        self.root = self.make_project("workspace")
        self.logs = self.root / "quality_reports" / "session_logs"
        self.state = self.home / ".codex" / "research-log-state-v1"

    def make_project(self, name):
        root = self.fixture / name
        (root / ".git").mkdir(parents=True)
        (root / "quality_reports" / "session_logs").mkdir(parents=True)
        (root / "quality_reports" / "plans").mkdir()
        return root

    def hook(self, event, *, chat="chat-a", turn="turn-1", root=None, **extra):
        payload = {
            "hook_event_name": event,
            "session_id": chat,
            "turn_id": turn,
            "cwd": str(self.root if root is None else root),
            "permission_mode": "default",
            **extra,
        }
        proc = subprocess.run(
            [sys.executable, "-c", LAUNCHER, str(HOOK_DIR / SCRIPTS[event]), str(self.home)],
            cwd=self.root, input=json.dumps(payload), check=True, text=True,
            encoding="utf-8", capture_output=True, timeout=8,
        )
        self.assertEqual(proc.stderr, "")
        return json.loads(proc.stdout) if proc.stdout else None

    def activate(self, name=EXIT, **extra):
        return self.hook("UserPromptSubmit", prompt=f"Research log: {name}\nFit the model.", **extra)

    def test_unmarked_chat_ignores_other_logs_without_writes(self):
        other = self.logs / AUDIT
        other.write_bytes(b"unrelated work\n")
        self.assertIsNone(self.hook("UserPromptSubmit", prompt="Explain the earlier result."))
        for _ in range(16):
            self.assertIsNone(self.hook("Stop"))
        self.assertIsNone(self.hook("PreCompact", trigger="auto"))
        self.assertIsNone(self.hook("SessionStart", source="compact"))
        self.assertIsNone(self.hook("SessionStart", source="resume"))
        self.assertFalse(self.state.exists())
        self.assertEqual(other.read_bytes(), b"unrelated work\n")

    def test_advisory_targets_only_explicit_log_once(self):
        current, other = self.logs / EXIT, self.logs / AUDIT
        current.write_bytes(b"exit notes\n")
        other.write_bytes(b"audit notes\n")
        self.assertIn(EXIT, json.dumps(self.activate()))
        other.write_bytes(b"newer audit notes\n")
        self.assertIsNone(self.hook("Stop", turn="different-turn"))
        message = self.hook("Stop")
        self.assertEqual(set(message), {"systemMessage"})
        self.assertIn(EXIT, message["systemMessage"])
        self.assertNotIn(AUDIT, message["systemMessage"])
        self.assertIsNone(self.hook("Stop"))

    def test_actual_log_update_suppresses_advisory(self):
        self.activate()
        (self.logs / EXIT).write_bytes(b"verified milestone\n")
        self.assertIsNone(self.hook("Stop"))
        restored = self.hook("SessionStart", source="resume")
        self.assertIn(EXIT, json.dumps(restored))

    def test_read_only_and_plan_turns_take_precedence(self):
        self.activate()
        for turn, prompt, mode in (
            ("turn-2", "Research log: continue\nRead-only investigation only.", "default"),
            ("turn-3", f"Research log: {AUDIT}\nDo not modify any project files.", "default"),
            ("turn-4", "Research log: continue\nPlan the rerun.", "plan"),
        ):
            self.assertIsNone(self.hook("UserPromptSubmit", turn=turn, prompt=prompt, permission_mode=mode))
            self.assertIsNone(self.hook("Stop", turn=turn))
            self.assertIsNone(self.hook("PreCompact", turn=turn))
            self.assertIsNone(self.hook("SessionStart", source="resume"))
        self.assertEqual(list(self.logs.iterdir()), [])
        resumed = self.activate("continue", turn="turn-5")
        self.assertIn(EXIT, json.dumps(resumed))

    def test_compaction_restores_only_bound_log_and_exact_plan(self):
        plans = self.root / "quality_reports" / "plans"
        (self.logs / EXIT).write_bytes(b"exit notes\n")
        (plans / EXIT).write_bytes(b"exit plan\n")
        (plans / AUDIT).write_bytes(b"newer unrelated plan\n")
        self.activate()
        self.assertIsNone(self.hook("SessionStart", source="compact"))
        self.assertIsNone(self.hook("PreCompact", trigger="manual", turn="unmarked"))
        self.assertIsNone(self.hook("SessionStart", source="compact"))
        self.assertIsNone(self.hook("PreCompact", trigger="auto"))
        message = json.dumps(self.hook("SessionStart", source="compact"))
        self.assertIn("session_logs/" + EXIT, message)
        self.assertIn("plans/" + EXIT, message)
        self.assertNotIn(AUDIT, message)
        self.assertEqual((self.logs / EXIT).read_bytes(), b"exit notes\n")

    def test_unmarked_turn_clears_interrupted_turn_checkpoint(self):
        self.activate()
        self.hook("PreCompact")
        self.assertIsNone(self.hook("UserPromptSubmit", turn="turn-2", prompt="What does hazard mean?"))
        self.assertIsNone(self.hook("SessionStart", source="compact"))
        self.assertIsNone(self.hook("SessionStart", source="resume"))
        self.assertIsNone(self.hook("Stop", turn="turn-2"))
        self.assertIn(EXIT, json.dumps(self.activate("continue", turn="turn-3")))

    def test_workspace_and_session_isolation(self):
        self.activate()
        self.hook("PreCompact")
        self.assertIsNone(self.hook("Stop", chat="chat-b"))
        self.assertIsNone(self.hook("SessionStart", chat="chat-b", source="resume"))
        other_workspace = self.make_project("other-workspace")
        self.assertIsNone(self.hook("SessionStart", root=other_workspace, source="resume"))
        self.activate(AUDIT, chat="chat-b")
        self.assertIn(AUDIT, self.hook("Stop", chat="chat-b")["systemMessage"])
        self.assertIn(EXIT, json.dumps(self.hook("SessionStart", source="compact")))
        self.assertEqual(len(list(self.state.glob("*.json"))), 2)

    def test_switching_keeps_subdirectory_binding_and_off_clears_it(self):
        self.activate()
        subdir = self.root / "quality_reports"
        self.assertIn(EXIT, json.dumps(self.hook("SessionStart", root=subdir, source="resume")))
        self.activate(AUDIT, turn="turn-2", root=subdir)
        self.assertIsNone(self.hook("Stop", turn="turn-1"))
        self.assertIn(AUDIT, self.hook("Stop", turn="turn-2")["systemMessage"])
        self.assertIsNone(self.activate("off", turn="turn-3"))
        self.assertIsNone(self.hook("SessionStart", source="resume"))
        self.assertIsNone(self.activate("continue", turn="turn-4"))

    def test_invalid_or_unscoped_directives_skip(self):
        for name in ("../" + EXIT, "2026-02-31_invalid.md", "all.md", "continue"):
            self.assertIsNone(self.activate(name))
        self.assertIsNone(self.activate(chat=None))
        self.assertIsNone(self.activate(turn=None))
        self.assertIsNone(self.activate(root=self.fixture))
        self.assertIsNone(self.hook("UserPromptSubmit", prompt=f"Here is an example.\nResearch log: {EXIT}"))
        self.assertFalse(self.state.exists())


if __name__ == "__main__":
    unittest.main(verbosity=2)
