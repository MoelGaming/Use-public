# M9 system integration: source boundary and native gates

Status: portable candidate only (2026-12-27). The inspected project at
`2f6422e6808dbdc32556a9992b05f6ec4b56593d` has the Use application
(`com.moelgaming.use`, iOS 26.5 minimum), unit and UI-test targets. It contains
no WidgetKit or LockedCameraCapture extension target or app group entitlement.
No target, signing identity, profile, capability, shared container, device
configuration or external account has been changed by this candidate.

## 1. Authenticated navigation

`UseQuickRoute` represents scan, manual add, Going Bad, item detail,
scan-to-compartment and grocery-mode navigation only. Its URL parser
accepts the proposed reverse-DNS scheme `com.moelgaming.use://quick/v1/`
with strict route names and optional canonical UUIDs as dictated by each
route. No query, fragment, credentials, escaped payload, arbitrary URL,
barcode value or destructive operation may be accepted. A custom scheme
is **not** authentication or evidence of the sender: another app may
register it, too. The system opens the containing app; it must not forward
incoming URLs or execute instructions from them.

The main app should offer the typed request to an in-memory
`QuickRouteQueue`. Consume it only when the foreground scene is active
and no current sheet, unsaved draft or conflicting navigation is being
presented. Resolve IDs against live storage/item data. A missing item
shows an unavailable state, and an absent/moved compartment or deleted
unit opens a location picker. Never silently choose another location.
Recheck on Save because a valid destination may be deleted after routing.
An active receipt prevents duplicate modal delivery and mismatched late
dismissal. A conflicting deferred request may be dropped by explicit
Cancel; none is durably stored across app relaunch. All flows retain
ordinary confirmation before any repository writes.

Future native hooks:

- Register the app-owned URL scheme in the containing target only after
  checking its actual project settings. `onOpenURL` parses with
  `UseQuickRoute(url:)` and passes the typed value to the router.
- Widget taps can use `widgetURL(_:)` with a constant typed route URL.
  Do not put inventory UUIDs or product names in widget payloads.
- On iOS 26+, a foreground App Intent can declare
  `static let supportedModes: IntentModes = .foreground(.immediate)`
  and `static let authenticationPolicy: IntentAuthenticationPolicy =
  .requiresAuthentication`. Use a fixed AppEnum for Scan and Manual Add,
  not a string or external URL parameter. Its `perform()` hands a typed
  value to the active app router and returns a generic result. No
  repository mutation, lookup, network operation or sensitive response
  from the intent.
- For a ControlWidgetButton use a native `OpenIntent` with that fixed
  AppEnum target, included in both app and Widget extension targets.
  Verify the App Intent actually opens/dispatches in the app process,
  including cold launch, rather than relying on a global singleton
  in an extension process. In iOS 26 foreground modes supersede using
  the older `openAppWhenRun` flag as the normal solution.
- Add the App Shortcuts/Controls only after a real SDK build with
  the app router and extension membership. The user manually chooses the
  control or shortcut in supported system surfaces; no automatic change
  to Control Center, Action button or Lock Screen configuration.

Apple: [custom URL schemes](https://developer.apple.com/documentation/Xcode/defining-a-custom-url-scheme-for-your-app),
[widget links](https://developer.apple.com/documentation/widgetkit/linking-to-specific-app-scenes-from-your-widget-or-live-activity),
[control creation](https://developer.apple.com/documentation/widgetkit/creating-controls-to-perform-actions-across-the-system),
[intent runtime modes](https://developer.apple.com/documentation/appintents/appintent/supportedmodes-5zhmb),
[required authentication](https://developer.apple.com/documentation/appintents/intentauthenticationpolicy/requiresauthentication).

## 2. Read-only aggregate widgets

Start with generic Home/Lock Screen widgets opening Going Bad or scan in
the authenticated app. Do not start with interactive saves, toggles,
individual items or app-wide data sharing.

`UseWidgetSnapshot` is a small, versioned JSON document: aggregate item
and attention counts, generation and expiry times, schema version. No
individual names, IDs, barcodes, item dates, locations, profile, or
inventory file. Publish only after explicit Home summary opt-in; default
off. Recompute from the same authoritative local projections as
Home, after a successful mutation, and while entering the active scene.
The expiry is the next local midnight or 24 hours, whichever is earlier.
Never represent a missing/expired/corrupt snapshot as zero items. A
clock-backwards or future timestamp similarly cannot render counts.

Privacy defaults:

- Lock Screen accessory widget families always render generic copy such
  as "Open Use" with no count, urgent indicator, product detail or
  changed-state signal. Controls are stateless navigation buttons.
- Home family may render the aggregate only when opted in and the
  system is not privacy-redacting the view. Apply SwiftUI
  `privacySensitive()` and read the privacy redaction reason to choose
  generic copy. If the surface cannot be classified safely, use generic
  copy. Some Home-family widgets may also appear in mirrored or StandBy
  contexts; opt-in must explain this limitation and use platform privacy
  protections rather than infer actual lock state from an arbitrary flag.
- Widget placeholders and screenshots used in the gallery must not
  read the actual inventory; use fixed generic placeholders. Never
  include real aggregate counts in accessibility labels for redacted views.

Once separately approved, create a Widget extension using Xcode's
template. Choose minimal target membership: the snapshot and route
value code only, never the main SwiftData container or repository.
Add a dedicated app group only if required for the Home aggregate, and
register/enable the group for the app and widget identities. Verify the
exact entitlements and provisioning profiles for both with the user's
actual team. Do not assume the current personal signing arrangement
supports this capability; group registration and extension signing are
separate gates. The group is an access boundary, not a way to make
existing private SwiftData accessible to the widget.

The app should write only the bounded JSON to a fixed file in the
approved group container via atomic replacement, using file data
protection appropriate for content available only after unlock. Verify
protection attributes after writing. A missing group URL or any file
error fails to generic display, not a fallback shared inventory store.
Use `UseWidgetSnapshot.decode` and check file size before reading; reject
unknown format/extra fields/invalid counts. Store opt-in state separately
or remove the snapshot on opt-out and request timeline reload. A
timeline should include an expired/unavailable entry at the deadline;
request refresh after app updates using
`WidgetCenter.shared.reloadTimelines(ofKind:)`. WidgetKit owns update
scheduling and may defer reloads; no guaranteed instantaneous freshness.
If opt-out/deadline redaction cannot be shown reliably on actual devices,
ship navigation-only widgets. Do not claim that deleting the file
instantly erases previously cached OS rendering.

Apple: [Widget extension and privacy](https://developer.apple.com/documentation/widgetkit/creating-a-widget-extension),
[timelines](https://developer.apple.com/documentation/widgetkit/timeline),
[WidgetKit strategy](https://developer.apple.com/documentation/widgetkit/developing-a-widgetkit-strategy),
[App Groups setup](https://developer.apple.com/documentation/xcode/configuring-app-groups),
[app group entitlement](https://developer.apple.com/documentation/BundleResources/Entitlements/com.apple.security.application-groups),
[capability/profile changes](https://developer.apple.com/help/account/identifiers/enable-app-capabilities).

## 3. LockedCameraCapture: feasibility, not enabled

Apple introduced this extension mechanism in iOS 18, so the declared
iOS 26.5 minimum satisfies the OS baseline. That alone does not prove
support for the project's signing flow, iPhone camera pipeline or
extension target. Xcode must separately create and build a Locked
Camera Capture extension. The shared `CameraCaptureIntent` belongs to
the app, Widget control extension and locked capture extension targets.
The extension provides a `LockedCameraCaptureExtension` with a
`LockedCameraCaptureUIScene` containing the session object. Apple
requires an active camera experience with `AVCaptureEventInteraction`
and camera authorization; absent this the extension may terminate.
If permission was not granted, the system can require unlock and launch
the containing app for normal permission handling. Current Use uses
VisionKit DataScannerViewController in the app; do not assume that
controller is suitable or extension-safe. Validate an isolated
AVFoundation camera implementation against the real native SDK first.

The locked extension is explicitly restricted from network resources,
ordinary shared app containers and shared preferences. Do not give it
inventory, a group entitlement, SwiftData, online lookup, profile data
or storage IDs via CameraCaptureIntent appContext. No reuse of an
authenticated product resolver. Only a user-initiated camera payload
should leave the locked stage. A conservative first prototype captures
one bounded image into the system session content directory, not into
the Photos library or another shared container. Recognition/lookup/save
can remain in the authenticated app; evaluate extension-local barcode
recognition only as a later camera-only improvement.

Use the system-managed `LockedCameraCaptureSession.sessionContentURL`
to stage the camera payload. A user action to continue calls the
session's `openApplication(for:)` with an NSUserActivity whose activity
type is `NSUserActivityTypeLockedCameraCapture`; it can fail when
authentication/unlock fails. Do not use any custom bypass, keep showing
the capture UI until the user cancels or successfully unlocks, and never
perform a lookup/save in the extension. The containing app observes
`LockedCameraCaptureManager.sessionContentUpdates` after authentication;
validate system-supplied session directories and fixed filenames (one
bounded image, no arbitrary path/symlink, no executable or URL
payload). Treat capture data as untrusted; review and confirm through
ordinary scanner/add form. Invalidate the specific system session via
`invalidateSessionContent(at:)` only when the user has canceled the
draft or its intended content is safely handled. No auto import,
background lookup, inventory mutation, or automatic re-pair/sign step.

If native SDK, capability, signing, camera permission, authentication
or extension lifecycle cannot be verified, the safe initial feature is
the normal authenticated Scan/Manual Add control. Do not ship a
simulated locked camera, remove passcode, or imply this capability has
been tested.

Apple: [locked camera implementation](https://developer.apple.com/documentation/LockedCameraCapture/Creating-a-camera-experience-for-the-Lock-Screen),
[CameraCaptureIntent](https://developer.apple.com/documentation/appintents/cameracaptureintent),
[session content](https://developer.apple.com/documentation/lockedcameracapture/lockedcameracapturesession/sessioncontenturl),
[opening the authenticated app](https://developer.apple.com/documentation/lockedcameracapture/lockedcameracapturesession/openapplication%28for%3A%29),
[session manager](https://developer.apple.com/documentation/lockedcameracapture/lockedcameracapturemanager/sessioncontentupdates),
[session cleanup](https://developer.apple.com/documentation/lockedcameracapture/lockedcameracapturemanager/invalidatesessioncontent%28at%3A%29),
[Apple WWDC24: lock-screen camera restrictions and launch workflow](https://developer.apple.com/videos/play/wwdc2024/10204/).

## 4. Acceptance gates

Portable tests cover URL allowlist and round-trip, stale IDs/moved
compartments, duplicate/deferred presentation receipts, opt-in and
aggregate-only JSON, malformed/oversize/count validation, local-midnight
expiry and always-generic lock screen presentation. They cannot establish
native extension behavior.

Before enabling:

1. Build each target with the actual iOS SDK; inspect extension Info.plists,
   minimum OS, restricted entitlements, app group membership and exact
   signed provisioning profiles. Ensure no additional permission beyond
   camera required by the agreed scope. No signing mutation by this slice.
2. On isolated simulator data, test cold and warm routes, duplicate taps
   during a dirty draft, invalid/edited/deleted destination, cancellation,
   manual fallback and a deliberate confirmed Save, plus stale item route.
3. On an unlocked physical device, verify system controls/shortcut
   installation by user, foreground dispatch, camera/denied/unsupported
   fallback, and no data mutation without confirmation.
4. For widgets, verify empty/fresh/urgent counts, opted-out, malformed,
   stale and clock/time-zone change, protected-data unavailable, after
   lock/unlock, StandBy, device restart, opt-out and privacy settings.
   Use actual privacy redaction and confirm Lock Screen/accessibility
   trees contain only generic labels.
5. For a separately signed locked camera target, verify locked launch,
   permission-denied and cancellation/unlock failure with real device
   passcode retained, explicit camera payload, no network/shared inventory
   access, one bounded staged payload, authenticated review and cleanup.
   An extension crash, interrupted launch or repeated session must not
   create a duplicate item or disclose a barcode.
6. If any gate fails, retain normal app routes and manual addition; no
   production/TestFlight release or claim of full M9 platform integration.


### Root source integration in fifth slice

RootView now receives canonical UseQuickRoute URLs through onOpenURL (scheme intentionally unregistered), offers them to QuickRouteQueue, consumes only while active with no root sheet or cooperative local editor blocker. Notification taps route through the same gate. Live item/storage identities are resolved; unavailable or moved locations require explicit storage selection in AddItemView, never a silent substitute; destination still validated at Save. Native transitions and deferred request handling from actual system links are not proven by portable tests.


### Dormant native candidates

`NativeIntegrationCandidates/` contains static generic Home/Lock Scan/Manual widgets and a separately gated authenticated fixed-enum App Intent/Control sample with an official scene-handler bridge. Current project targets and scheme/scene registration are unchanged; no app group, entitlement, signing or native execution. Both files syntax-parsed with guarded branches enabled. Follow the [candidate README](../NativeIntegrationCandidates/README.md) only in a verified Apple SDK environment. Until then the normal authenticated scanner is the fallback.
