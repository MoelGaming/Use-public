# Use — Food Management

Native local-first iPhone app for fridge and freezer inventory, dates, waste history, scanning and recipe suggestions. Written in Swift and SwiftUI, using SwiftData. Core functionality works offline.

This repository is a clean public source snapshot, not an App Store or TestFlight release. Private repository history, individual signing configuration, internal developer plans and local Xcode workspace state are excluded. The app's current minimum target is iOS 26.5. App and test bundle IDs use a neutral public-project prefix; choose your own Apple signing team and unique bundle identifiers locally before physical installation.

## Get started on Mac

Read [Mac setup and Dot handoff](docs/HANDOFF_MAC.md) (Danish), [project instructions](AGENTS.md), [roadmap](docs/ROADMAP.md), [quality audit](docs/QUALITY_AUDIT_2026-12-27.md) and [release acceptance checklist](docs/RELEASE_ACCEPTANCE.md). Clone the repository, create your own development branch, open `Use.xcodeproj` and select the Use scheme and a compatible iPhone simulator.

The prior source candidate passed 146/146 portable Swift tests and syntax checks on 180 app/test Swift files. This is not a native Xcode build or physical-device validation. Native SwiftData migration and complete undo, extension activation, real camera/reminder behavior and release validation remain gated. See the roadmap and acceptance checklist. No real data or signing material is included.

Public visibility makes the code available for inspection and collaboration through GitHub. No additional open-source license is granted by this snapshot; contact the project owner before redistribution or use beyond permissions otherwise applicable.
