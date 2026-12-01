# Task-specific Codex research logs

2026-11-19 · User-authorized implementation

1. Bind a date-prefixed research log to an explicitly opted-in Codex session
   and turn. Save binding and recovery metadata outside the project.
2. Have Stop, PreCompact, and SessionStart use that binding. Skip unmarked,
   read-only, and plan turns. Keep reminders advisory and compaction
   checkpoints separate from milestone entries.
3. Move the November 19 final-GY exit section into the same-name task log.
   Verify the exact retained prefix and moved section against the preimage.
4. Test with realistic Codex payloads in temporary workspaces, including task
   switching, unrelated file changes, cross-session isolation, and read-only
   turns. Verify unrelated hook registrations, Git state and frozen sources.

## Verification

- Nine subprocess tests passed for the four registered logging handlers.
  They cover silent unbound turns, read-only and plan turns, scoped advisories,
  task switching, workspace and session isolation, and compact/resume recovery.
- The original 259,087-byte October log matches its pre-append copy exactly.
  The 1,775-byte November 19 entry matches the extracted section exactly.
- Verified the preceding hook registrations, unchanged Git HEAD and index, and
  all 42 frozen source hashes. The opt-in marker is documented in
  [Task-specific research logs](../../docs/session-logging.md).
