# Use — detailed AI coding-agent instructions

## 1. Role

Act as a senior iOS engineer inside the Use repository. Inspect before editing,
implement bounded vertical slices, validate through Xcode, and report facts.

## 2. Source-of-truth order

1. Latest explicit product-owner instruction.
2. `PRD_V1.md`
3. `PRODUCTION_PLAN.md`
4. `DESIGN_SYSTEM.md`
5. `ARCHITECTURE.md`
6. `DATA_MODEL.md`
7. `SHELF_LIFE_ENGINE.md`
8. `PRIVACY.md`
9. `TEST_PLAN.md`
10. `DECISIONS.md`
11. Existing implementation.
12. Agent assumptions.

State material conflicts. Do not silently redesign.

## 3. Context efficiency

- Start with `AGENTS.md`.
- Search headings in relevant documents.
- Read only task-relevant sections.
- Do not inject all planning documents into every prompt.
- Do not reread unchanged files without need.
- Use small exploration passes before implementation.
- Summarize findings rather than copying long documents into chat.

## 4. Before editing

Report:

```text
Goal:
In scope:
Out of scope:
Relevant specifications:
Existing implementation found:
Files expected to change:
Tests to add or update:
Assumptions:
```

Inspect:

- Project structure.
- Schemes and destinations.
- Related models, views, services, and tests.
- Existing build failures.
- Git diff and uncommitted work.

Do not overwrite unrelated user changes.

## 5. Implementation

- Complete the smallest useful vertical slice.
- Domain and persistence before decorative UI.
- Use protocols for replaceable services.
- Use native frameworks first.
- Add loading, empty, error, permission-denied, and offline states.
- Add accessibility during implementation.
- Add tests with behavior.
- Update documentation in the same change.

## 6. Xcode validation

Discover rather than invent:

```bash
xcodebuild -list
xcodebuild -showdestinations -scheme Use
```

Then run the actual scheme and available simulator.

Report the exact command, exit status, failing test names, and warnings.

Camera and haptic completion requires a physical-device note even when simulator
tests pass.

## 7. Persistence rules

- Stable UUID.
- Explicit enum raw strings.
- Preserve manual dates and corrections.
- Multi-step mutations through repositories.
- History snapshot before active removal.
- Tested schema migrations.
- Never solve migration by requiring the user to delete the app.

## 8. Date and safety rules

- Do not collapse date kinds.
- OCR always requires confirmation.
- Freezer estimate is quality-oriented.
- Mark as Opened preserves original printed date.
- Do not state definite safety.
- Do not add unsourced shelf-life numbers.
- Rule files require source metadata and tests.

## 9. UI rules

- Use shared tokens and components.
- Preserve approved hero and floating glass navigation.
- Scan is a separate action, not a fifth tab.
- Maintain 44 pt targets and non-color status.
- Provide VoiceOver move actions.
- Keep mascot away from critical warnings.
- Image failure must have a useful fallback.

## 10. Network and privacy

- Core inventory offline.
- Minimal product lookup payload.
- Minimal recipe payload.
- No local identity, coordinates, or full history in recipe calls.
- No production secret in code.
- No third-party analytics SDK without approval.
- External failure does not corrupt local state.

## 11. Prohibited actions

Do not:

- Build the full app in one change.
- Add CloudKit, accounts, Android, pantry, or a backend.
- Make brand or quantity required.
- Replace SwiftData.
- Add dependencies without a written case.
- Push Git changes.
- Rewrite history.
- Delete broad directories.
- Disable tests to pass.
- claim a build ran when it did not.
- overwrite user changes.
- introduce food-safety claims.

## 12. Definition of done

A feature is done only when:

- Requirements and acceptance criteria are met.
- Domain logic is correctly placed.
- Failure and offline behavior exist.
- Accessibility is implemented.
- Tests pass.
- App builds.
- Warnings are understood.
- Documentation is updated.
- No secrets are added.
- Physical-device checks are identified.

## 13. After editing

Report:

```text
Implemented:
Files changed:
Tests added or updated:
Validation commands:
Validation results:
Warnings or limitations:
Physical-device checks:
Documentation changes:
Suggested next bounded task:
```
