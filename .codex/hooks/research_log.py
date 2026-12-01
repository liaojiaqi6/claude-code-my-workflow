#!/usr/bin/env python3
"""Resolve one explicitly bound task log for the Codex logging hooks."""

from __future__ import annotations

import hashlib
import json
import os
import re
import sys
import tempfile
from dataclasses import dataclass
from datetime import date
from pathlib import Path

LOG_DIR = Path("quality_reports/session_logs")
PLAN_DIR = Path("quality_reports/plans")
LOG_NAME = re.compile(r"\d{4}-\d{2}-\d{2}_[A-Za-z0-9][A-Za-z0-9_-]{0,95}\.md")
DIRECTIVE = re.compile(r"Research log:\s*(\S+)", re.IGNORECASE)
READ_ONLY = re.compile(
    r"\bread[\s‐‑–-]+only\b|\b(?:do not|don't)\s+(?:edit|modify|write|update)\s+"
    r"(?:any\s+)?(?:project\s+files|files|logs|the\s+(?:log|workspace|repository))\b",
    re.IGNORECASE,
)


def valid_name(name: object) -> bool:
    if not isinstance(name, str) or LOG_NAME.fullmatch(name) is None:
        return False
    try:
        date.fromisoformat(name[:10])
    except ValueError:
        return False
    return True


@dataclass(frozen=True)
class WorkspaceSession:
    root: Path
    state_file: Path

    @classmethod
    def from_event(cls, event: dict) -> WorkspaceSession | None:
        cwd, session = event.get("cwd"), event.get("session_id")
        if not isinstance(cwd, str) or not Path(cwd).is_absolute():
            return None
        if not isinstance(session, str) or not session.strip():
            return None
        current = Path(cwd).resolve(strict=True)
        if not current.is_dir():
            return None
        root = next((p for p in (current, *current.parents) if (p / ".git").exists()), None)
        if root is None:
            return None
        namespace = os.path.normcase(str(root)) + "\0" + session
        key = hashlib.sha256(namespace.encode("utf-8")).hexdigest()
        state_dir = Path.home() / ".codex" / "research-log-state-v1"
        return cls(root, state_dir / f"{key}.json")

    def read_state(self) -> dict:
        try:
            value = json.loads(self.state_file.read_text(encoding="utf-8"))
        except (FileNotFoundError, ValueError):
            return {}
        return value if isinstance(value, dict) else {}

    def save_state(self, state: dict) -> None:
        self.state_file.parent.mkdir(parents=True, exist_ok=True)
        temporary = None
        try:
            with tempfile.NamedTemporaryFile(
                mode="w", encoding="utf-8", dir=self.state_file.parent, delete=False,
            ) as handle:
                temporary = Path(handle.name)
                json.dump(state, handle, ensure_ascii=True)
            temporary.replace(self.state_file)
        finally:
            if temporary is not None:
                temporary.unlink(missing_ok=True)

    def task_file(self, folder: Path, name: object) -> Path | None:
        if not valid_name(name):
            return None
        candidate = self.root / folder / str(name)
        if candidate.resolve() != candidate or (candidate.exists() and not candidate.is_file()):
            return None
        return candidate


def hook_context(event: str, message: str) -> dict:
    return {"hookSpecificOutput": {"hookEventName": event, "additionalContext": message}}


def log_digest(path: Path) -> str | None:
    if not path.is_file():
        return None
    return hashlib.sha256(path.read_bytes()).hexdigest()


def permit_turn(event: dict) -> str | None:
    turn = event.get("turn_id")
    return turn if isinstance(turn, str) and turn and event.get("permission_mode") != "plan" else None


def prompt_submit(scope: WorkspaceSession, event: dict) -> dict | None:
    """Bind and activate a log for this turn after an explicit user directive."""
    prompt = event.get("prompt")
    turn = permit_turn(event)
    if not isinstance(prompt, str):
        return None
    first = next((line.strip() for line in prompt.splitlines() if line.strip()), "")
    directive = DIRECTIVE.fullmatch(first)
    state = scope.read_state()
    choice = directive.group(1) if directive else None
    if choice and choice.lower() == "off":
        if state:
            scope.save_state({})
        return None
    name = state.get("log") if choice and choice.lower() == "continue" else choice
    log = scope.task_file(LOG_DIR, name)
    if not turn or not log or READ_ONLY.search(prompt):
        if state.get("restore") or state.get("active_turn") or state.get("checkpoint"):
            scope.save_state({"log": state.get("log"), "restore": False})
        return None

    scope.save_state({
        "log": log.name, "restore": True, "active_turn": turn, "initial_digest": log_digest(log),
    })
    return hook_context(
        "UserPromptSubmit",
        f"The user enabled milestone logging for this turn in {LOG_DIR.as_posix()}/{log.name}. "
        "Record approved decisions, verified results, or handoff notes there when needed. "
        "Create the file only for a substantive milestone. Follow any narrower user constraints.",
    )


def active_log(scope: WorkspaceSession, event: dict, state: dict) -> Path | None:
    turn = permit_turn(event)
    if not turn or turn != state.get("active_turn") or not state.get("restore"):
        return None
    return scope.task_file(LOG_DIR, state.get("log"))


def stop(scope: WorkspaceSession, event: dict) -> dict | None:
    """Offer one advisory after an opted-in turn whose log content is unchanged."""
    state = scope.read_state()
    log = active_log(scope, event, state)
    if log is None:
        return None
    scope.save_state({"log": log.name, "restore": True})
    if log_digest(log) == state.get("initial_digest"):
        return {"systemMessage": (
            f"Research log for this turn: {LOG_DIR.as_posix()}/{log.name}. "
            "If this turn reached a research milestone, record it there."
        )}
    return None


def pre_compact(scope: WorkspaceSession, event: dict) -> None:
    """Write a scoped runtime checkpoint outside the research log."""
    state = scope.read_state()
    log = active_log(scope, event, state)
    if log is not None:
        state["checkpoint"] = {
            "log": log.name, "turn": event["turn_id"],
        }
        scope.save_state(state)


def session_start(scope: WorkspaceSession, event: dict) -> dict | None:
    """Restore only the session's bound log path and its exact same-name plan."""
    source = event.get("source")
    if source not in ("compact", "resume") or event.get("permission_mode") == "plan":
        return None
    state = scope.read_state()
    if not state.get("restore"):
        return None
    log = scope.task_file(LOG_DIR, state.get("log"))
    if log is None:
        return None
    checkpoint = state.get("checkpoint")
    if source == "compact" and (
        not isinstance(checkpoint, dict)
        or checkpoint.get("log") != log.name
        or not state.get("active_turn")
        or checkpoint.get("turn") != state.get("active_turn")
    ):
        return None
    paths = [f"Bound research log: {LOG_DIR.as_posix()}/{log.name}."]
    plan = scope.task_file(PLAN_DIR, log.name)
    if plan and plan.is_file():
        paths.append(f"Task plan: {PLAN_DIR.as_posix()}/{plan.name}.")
    paths.append("Use these references only if continuing this task. A new turn requires explicit logging opt-in.")
    return hook_context("SessionStart", " ".join(paths))


def run(event_name: str) -> None:
    """Run the matching handler and keep malformed or unavailable hooks advisory."""
    handlers = {
        "UserPromptSubmit": prompt_submit, "Stop": stop,
        "PreCompact": pre_compact, "SessionStart": session_start,
    }
    try:
        event = json.load(sys.stdin)
        if not isinstance(event, dict) or event.get("hook_event_name") != event_name:
            return
        scope = WorkspaceSession.from_event(event)
        if scope is not None:
            output = handlers[event_name](scope, event)
            if output is not None:
                print(json.dumps(output, ensure_ascii=True))
    except (OSError, ValueError, RuntimeError):
        return


if __name__ == "__main__":
    run("UserPromptSubmit")
