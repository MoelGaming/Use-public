# OpenCode ACP workflow in Xcode 26

## 1. Integration model

Xcode starts OpenCode as an ACP-compatible subprocess using:

```bash
opencode acp
```

The project root must contain `AGENTS.md`.

Use the absolute executable path in Xcode to avoid GUI `PATH` differences:

```bash
command -v opencode
```

## 2. Protocol distinction

- ACP connects Xcode's coding assistant to OpenCode.
- MCP can expose Xcode capabilities to an agent outside Xcode.

This repository primarily assumes the ACP workflow inside Xcode.

## 3. Session start

Start each bounded task with:

```text
/use-status
```

Then plan:

```text
/use-plan <task>
```

Review:

- Scope.
- Files.
- tests.
- assumptions.
- Existing uncommitted changes.

Implement only after approval:

```text
/use-implement <task>
```

Then review:

```text
/use-review <task>
```

## 4. Context strategy

OpenCode automatically discovers `AGENTS.md`.

Do not make every planning document always-loaded. For each task:

- Product behavior: PRD.
- UI: Design System.
- persistence: Data Model.
- domain/service boundaries: Architecture.
- dates: Shelf-Life Engine.
- networking/data: Privacy.
- verification: Test Plan.

Ask the agent to search headings and read targeted sections.

## 5. Xcode feedback loop

Preferred loop:

1. Agent inspects.
2. Agent plans.
3. Agent edits one slice.
4. Xcode build.
5. Relevant tests.
6. Review diagnostics.
7. Physical-device note if needed.
8. Git diff review.
9. Documentation update.
10. Commit.

Do not defer all compiling until the end of a large milestone.

## 6. Safe prompts

Good:

```text
Implement manual creation of StorageUnit and Compartment, including isolated
SwiftData tests. Do not implement scanning or the visual layout editor.
```

Bad:

```text
Build the complete app.
```

Good:

```text
Inspect the current Add Item feature and propose the smallest vertical slice for
unknown barcode fallback. Do not edit files.
```

## 7. Model use

The repository does not force a provider or model. Choose according to the task:

- Strong model for architecture, domain logic, migrations, and code changes.
- Lower-cost model or read-only subagent for file discovery and documentation
  lookup when reliable.
- Keep final implementation and validation under one accountable primary agent.

Do not let a cheap retrieval model make unsupervised safety or migration
decisions.

## 8. Recovery

If an agent makes overly broad changes:

1. Stop the turn.
2. Inspect `git status` and `git diff`.
3. Revert only agent changes, preserving user work.
4. Narrow the task.
5. Use `/use-plan`.
6. Reimplement the smallest slice.

OpenCode must not run `git reset --hard` or broad recursive deletion.
