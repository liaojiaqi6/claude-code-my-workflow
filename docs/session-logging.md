# Task-specific research logs in Codex

Use one log per research task for approved design decisions, verified results,
and handoffs. Keep quick questions, read-only investigations, and plan-mode
turns outside the logging workflow.

To enable logging for a work turn, put one of these on the first nonblank line
of the chat message, followed by the request.

```text
Research log: 2026-11-19_final_gy_exit.md
Research log: continue
Research log: off
```

A filename binds the current workspace and Codex session to that task under
`quality_reports/session_logs/`. Use `continue` on a later work turn for the
same task. Use a different filename for a different task, and use `off` to
clear the binding. A turn without the directive is outside the logging
workflow. Explicit read-only or plan-mode turns take precedence over opt-in.
To resume the same research task in a new chat, name its log explicitly.

The submit hook shares the exact log path with the assistant. The Stop hook
can display one advisory when an opted-in turn leaves that log's content
unchanged. The PreCompact hook saves a checkpoint in local runtime state. The
SessionStart hook restores the path of the bound log and, when available, the
plan with exactly the same filename under `quality_reports/plans/`. Runtime
checkpoints are stored outside the repository in
`~/.codex/research-log-state-v1/`. Research notes belong in the task log.

Codex may ask you to review the new project `UserPromptSubmit` hook. Use
`/hooks` to see its source and trust status.
