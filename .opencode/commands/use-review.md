---
description: Review Use changes against requirements without broad rewrites
agent: plan
---

Review target: $ARGUMENTS

Read `AGENTS.md` and the task-relevant requirements. Inspect `git diff`,
affected files, tests, and documentation. Do not edit files.

Prioritize findings by:

1. Data loss or migration risk.
2. Food-date semantic or safety wording errors.
3. Privacy or secret exposure.
4. Functional requirement failures.
5. Accessibility.
6. Test gaps.
7. Architecture and maintainability.
8. Visual consistency.

For every finding, cite the file and explain the smallest correction.
