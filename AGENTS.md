# Use project instructions

Use is a local-first iPhone app for tracking fridge and freezer food, storage
location, printed dates, opening dates, freezer quality estimates, waste
outcomes, and recipe matches.

## Locked scope

- iPhone only.
- iOS 26 only.
- Swift and SwiftUI.
- SwiftData local persistence.
- One person and one device in v1.
- No required account, CloudKit, or backend.
- Fridge and freezer only.
- Quantity and brand are optional.
- Camera workflows always have manual fallbacks.
- Core inventory works offline.
- No unrestricted production API key in the app.
- Accessible list alternatives are required for visual and drag interactions.

## Read documents lazily

Do not preload every file.

Always consult:

- Product boundary or behavior: `docs/PRD_V1.md`
- Implementation process: `docs/AI_INSTRUCTIONS.md`

Then load only what the task needs:

- Architecture: `docs/ARCHITECTURE.md`
- Persistence: `docs/DATA_MODEL.md`
- UI: `docs/DESIGN_SYSTEM.md`
- Shelf life or dates: `docs/SHELF_LIFE_ENGINE.md`
- Privacy or networking: `docs/PRIVACY.md`
- Tests: `docs/TEST_PLAN.md`
- Milestone order: `docs/ROADMAP.md`
- ACP workflow: `docs/OPENCODE_XCODE_WORKFLOW.md`

Use heading search or targeted reads before reading a long document in full.

## Required task workflow

Before edits, report:

- Goal
- In scope
- Out of scope
- Relevant specifications
- Files expected to change
- Tests to add or update
- Assumptions

After edits, report:

- Implemented
- Files changed
- Tests added or updated
- Validation commands and results
- Warnings or limitations
- Physical-device checks
- Documentation changes

## Engineering rules

- Inspect existing code before proposing files.
- Implement one bounded vertical slice at a time.
- Prefer Apple frameworks and no third-party dependencies.
- Keep shelf-life logic deterministic and outside SwiftUI views.
- Preserve manual user corrections.
- Treat `use by`, `best before`, opening estimates, and freezer quality estimates as distinct semantics.
- Never claim food is safe merely because a date calculation says so.
- Use protocols for product lookup, scanning, notifications, recipes, clock, and rule loading.
- Add tests with every behavioral change.
- Run the actual Xcode build and relevant tests.
- Never claim validation that was not executed.
- Do not push, rewrite history, delete broad directories, or commit secrets.

## Design rules

- Use centralized tokens and reusable components.
- Preserve the approved full-bleed hero and floating glass navigation.
- Maintain non-color indicators and 44 pt targets.
- Support Dynamic Type, VoiceOver, Reduce Motion, and accessible item movement.
- Keep the mascot out of critical warnings and dense inventory UI.

## Documentation

When behavior changes, update the affected documentation in the same change.
Record material decisions in `docs/DECISIONS.md`.

## Development environment

The primary coding workflow runs through OpenCode in the terminal, not through
Xcode ACP.

Work directly in the repository containing Use.xcodeproj. Do not create a
separate copy of the source code.

Use command-line tools for normal validation:

- `xcodebuild -list`
- `xcrun simctl list devices available`
- `xcodebuild build`
- `xcodebuild test`

Xcode is primarily used for simulator interaction, SwiftUI previews, signing,
capabilities, physical-device testing, archiving, and TestFlight distribution.

Before creating new source files, determine whether the relevant Xcode group is
a synchronized folder. If it is not, ensure new files are added to the correct
target without rewriting unrelated project settings.

Never assume a simulator name, scheme, or destination. Inspect the available
values first.
