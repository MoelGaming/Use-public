# Dormant native navigation candidates

These samples are **outside** the existing Xcode synchronized Use target.
They have not been added to any build, signed, installed, or tested with
the Apple SDK. No scheme, entitlement, App Group, project file, signing
identity or device setting is changed. The current app's safe authenticated
navigation remains the fallback.

## Navigation-only Widgets (first native tranche)

`UseNavigationWidgets.swift` defines two static navigation widgets, Scan
and Add manually. Each offers small/medium Home Screen and inline/circular/
rectangular accessory families. Their static provider emits identical generic
content for gallery, snapshot and timeline; it never loads any inventory
or data store. No app group or network is needed for these widgets. Each
uses the shared `UseQuickRoute` constant URL, never a user-supplied string
or inventory identifier. Tapping the widget requests navigation to the
ordinary containing app for subsequent user confirmation. It is not a
locked camera or a quick save.

After user authorization and native environment availability:

1. In Xcode add a dedicated Widget Extension target (iOS 26.5 or compatible
   deployment target) with a new extension identity subordinate to the
   actual app bundle `com.moelgaming.use`. Use the native template and
   embed the extension normally. Confirm the user's signing arrangement
   supports the new extension's profile; do not assume the previous
   single-app setup covers it.
2. Assign `UseNavigationWidgets.swift` only to the Widget extension.
   Include the existing pure `Use/Domain/SystemIntegration/UseQuickRoute.swift`
   in both app and extension target membership. Do not copy SwiftData,
   product lookup, profile, camera, AppEnvironment, or inventory sources
   into the extension. Replace the template bundle entry point rather than
   retaining two `@main` declarations.
3. Enable the Swift compilation condition `USE_NAVIGATION_WIDGET_TARGET`
   in the Widget extension only. Leave both control conditions off.
4. Register the scheme defined by `UseQuickRoute.scheme` in the
   containing app after approval; use the existing strict `onOpenURL`
   handler and foreground queue. A custom scheme is not an authentication
   mechanism; never forward a URL or treat it as permission to mutate.
5. Native-build the extension and host. Compare Info.plists, permissions,
   IDs, signing/provisioning and embedding. No group capability is needed.
   Inspect rendered widgets in all declared families and with Dynamic
   Type, dark/tinted modes, VoiceOver, privacy settings and StandBy.
6. On isolated simulator data and subsequently the owner's unlocked
   physical phone, choose each widget and tap it from Home and Lock
   Screen (retain passcode). Confirm the OS opens the app through its
   usual authentication path, root receives one typed request, neither
   widget can save or scan while locked, a dirty/modal flow is not
   interrupted, and manual/denied/unsupported camera paths remain available.
   Generic copy remains identical regardless of real inventory.

Apple:
[widget extension](https://developer.apple.com/documentation/widgetkit/creating-a-widget-extension),
[widget family sizes](https://developer.apple.com/documentation/widgetkit/supporting-additional-widget-sizes),
[background rendering](https://developer.apple.com/documentation/widgetkit/displaying-the-right-widget-background),
[deep links](https://developer.apple.com/documentation/widgetkit/linking-to-specific-app-scenes-from-your-widget-or-live-activity),
[custom scheme cautions](https://developer.apple.com/documentation/Xcode/defining-a-custom-url-scheme-for-your-app).

## Optional Controls candidate (second tranche, off by default)

`UseNavigationControls.swift` contains an additional fixed AppEnum,
an `OpenIntent` adopting `TargetContentProvidingIntent`, a containing
app view modifier to hand off a typed request, and two static Control
Widgets. These are **not** registered with the navigation-only bundle
unless `USE_NAVIGATION_CONTROL_SCENE_READY` is set. Before the scene
condition is present, the intent fails with a generic unavailable error;
there is no dummy success or attempt to access repository state.

Apple documents `OpenIntent` for opening the containing app via a
ControlWidgetButton; the intent is required in both containing app and
Widget extension targets. In iOS 26, the intent can use
`supportedModes = .foreground(.immediate)` and
`authenticationPolicy = .requiresAuthentication`. Apple's
`TargetContentProvidingIntent` and SwiftUI
`onAppIntentExecution(_:perform:)` provide a typed scene delivery
mechanism, unlike an extension-process singleton. The callback can run
before the app becomes active and before the intent's perform method.
The route still must await the existing root queue and scene/modal gate.

Future integration, only after the widget-only tranche works:

1. Include `UseNavigationControls.swift` and the shared route file in both
   app and widget targets. Set `USE_NAVIGATION_CONTROL_TYPES` if building
   the dormant intent, but **do not** set the scene-ready condition yet.
2. In the actual containing app, verify scene routing and the generated
   application scene manifest. Apple requires
   `UIApplicationSupportsMultipleScenes = YES` for cold-launch intent
   scene routing even for a single scene app. This is a separate project
   setting review (not changed by this sample). Verify the intended
   WindowGroup matches `UseNavigationOpenIntent.sceneIdentifier` via
   `handlesExternalEvents(matching:)`. Check scheme links still go to
   the same ordinary scene without duplicate windows.
3. Connect the candidate `receiveUseNavigationControl(enqueue:)` view
   modifier exactly once at the app's root scene to the existing
   authenticated typed request queue, rather than a direct modal/camera
   call. The app's route consumer must enforce active scene and no
   outstanding form/sheet; it can wait or decline a duplicate.
   Never add the modifier to multiple descendant views.
4. Set `USE_NAVIGATION_CONTROL_SCENE_READY` in both targets **only after**
   the hook is compiled and verified in a native build, together with
   `USE_NAVIGATION_CONTROL_TYPES`. The two controls then join the
   WidgetBundle. `perform()` returns no inventory information and performs
   no mutation. Scene routing is the only handoff, not an arbitrary URL,
   shared preference or fake singleton. If delivery cannot be verified,
   remove the scene-ready condition and ship widgets only.
5. Validate both actual Control Center actions, lock/unlock prompts,
   authorization denial, cold launch, existing foreground scene,
   stale/doubled requests and cancellation before any production signing.
   User configures supported Action button/Lock Screen controls manually;
   available surfaces depend on hardware/OS.

Apple:
[OpenIntent](https://developer.apple.com/documentation/appintents/openintent),
[Controls](https://developer.apple.com/documentation/widgetkit/creating-controls-to-perform-actions-across-the-system),
[foreground modes](https://developer.apple.com/documentation/appintents/appintent/supportedmodes-5zhmb),
[authentication](https://developer.apple.com/documentation/appintents/intentauthenticationpolicy/requiresauthentication),
[scene targeting](https://developer.apple.com/documentation/appintents/directing-app-intents-to-your-apps-scenes),
[SwiftUI scene delivery](https://developer.apple.com/documentation/swiftui/view/onappintentexecution%28_%3Aperform%3A%29).

## Explicit exclusions

This folder implements generic navigation only. No aggregate snapshot
reader is linked; no personal widget data, app group, private database,
network fetch, interactive saves, locked capture target or provisioned
extension is included.

See [M9 system integration design](../docs/SYSTEM_INTEGRATION_M9.md)
for the optional aggregate widget and separate locked-camera feasibility
gates. A real LockedCameraCapture extension requires its own verified
native target, signing, camera-only data boundary, active capture
interaction, actual permission and OS authentication before ordinary
lookup or save. Never bypass passcode or replace these steps with a
simulated locked camera.
