# Dissertation research and writing workflow, December 2

The owner requested a dedicated writing workspace, verified research handoffs and serialized Git writes for concurrent Local sessions. The task started on `main` at `5808cb4b9b4b9750b3d5d961ac8b2c95f8a7eab5`. At the start, `Paper/` contained only its tracked placeholder. [Initialization plan](../plans/2026-12-02_dissertation_workflow_01a1c470.md)

## Decisions and files

- The [root instructions](../../AGENTS.md) assign empirical work and validation to research. Routine research and writing use `main`. Branch switches in the shared checkout and creation of branches or worktrees require explicit approval. The root README now points to these conventions.
- The [writing instructions](../../Paper/AGENTS.md) limit the writer's changes to the dissertation workspace and the writer's own task log. Tables, figures, formatting scripts and dissertation references have dedicated locations. The [request and handoff guide](../../Paper/research_requests/README.md) identifies the responsible author for each file and the evidence required before a finding enters the manuscript.
- The [Git write helper](../../scripts/maintenance/Invoke-ProjectGitWrite.ps1) coordinates participating Local sessions through Git's common directory. The writer holds the turn across staging, diff review, commit and post-commit checks. Other Git clients require coordination with their owners.

## Verification and handoff

Two independent PowerShell processes invoked the helper from the root and from `Paper/`. The competing process was refused before its operation ran. A subsequent operation acquired the turn after both normal completion and a deliberate exception. The test used read-only operations inside the lock.

Only workflow initialization paths belong to this commit. The external checkpoint holds scoped preimages and Git state. The existing local settings, research outputs, Stata changes and deferred cleaner pair belong to earlier work. No dissertation findings or historical manuscript were adopted. The writing session can use an existing verified release or open its first empirical request when a chapter requires new evidence.
