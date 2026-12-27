# Use – handoff til Mac og din Dot (27. december 2026)

Use er en lokal iPhone-app til madstyring: køleskab/fryser, varer og placering, datoer, madspild, opskrifter og scanning. Appen er skrevet i Swift/SwiftUI med SwiftData. Der er intet krav om en konto, en backend eller Xcode-alternativer som xtool. På en Mac er Xcode den direkte og anbefalede udviklingsvej.

## 1. Koden og dens status

- Offentlig kildekodekopi: [MoelGaming/Use-public](https://github.com/MoelGaming/Use-public)
- `main` i dette nye repository indeholder den seneste rensede kildekodekandidat, ikke den ældre main fra det private udviklingsrepository.
- Den oprindelige udviklingshistorik, private opsætningsfiler og ejerens signing-team følger ikke med. Opret din egen lokale branch fra den offentlige `main` før ændringer.
- Testresultaterne nedenfor stammer fra den seneste oprindelige kildekodekandidat før rensning. Den offentlige kopi har samme app/testlogik, med neutral bundle-identitet og uden personlige signing-indstillinger.
- 146/146 portable Swift-tests bestod på Swift 6.4.4/Linux; 180 Swift-filer blev syntakskontrolleret. Det er **ikke** et Xcode-build, et native SwiftData-testresultat eller en fysisk iPhone-test.
- Udviklet: kamerafejlhåndtering/manuelle fallbacks, reminders op til 14 dage, onboarding, lokal profil, kategori og restmængde, inventarsøgning, valideret backup/restore, opskriftskort og lokale illustrationer, grocery mode, typed navigation, testisolering og syntetiske ydelsestests.
- Afventer: faktisk iOS-build, native unit- og UI-tests (to fulde isolerede UI-kørsler), V1→V2-migration og aktivering af komplet undo, WidgetKit/Controls og eventuelt LockedCameraCapture, samlet fysisk test. Kandidater til migration og systemintegration er ikke aktiveret i produktionsappen.

Start med [AGENTS.md](../AGENTS.md), [AI_INSTRUCTIONS.md](AI_INSTRUCTIONS.md), [ROADMAP.md](ROADMAP.md), [QUALITY_AUDIT_2026-12-27.md](QUALITY_AUDIT_2026-12-27.md) og [RELEASE_ACCEPTANCE.md](RELEASE_ACCEPTANCE.md). Brug de øvrige design-, privacy-, datamodel- og testdokumenter efter behov.

## 2. Installér Xcode på din Mac

1. Vælg Apple-menuen → Om denne Mac. Notér model og macOS-version. Projektets deployment target er iOS **26.5**. Brug Xcode **26.5 eller nyere**, som inkluderer iOS 26.5 SDK eller nyere, og som understøtter din Mac. Ifølge [Apples officielle krav](https://developer.apple.com/xcode/system-requirements/) kræver Xcode 26.5/26.6 macOS Tahoe 26.2 eller nyere, mens Xcode 27 kræver Tahoe 26.6 eller nyere. Vælg den stabile version, der passer til din Mac og din iPhones aktuelle iOS-version.
2. Hent Xcode fra [Mac App Store](https://apps.apple.com/app/xcode/id497799835) eller [Apple Developer Downloads](https://developer.apple.com/download/all/) (for en bestemt kompatibel version). Installér og åbn Xcode. Accepter selv licensen og eventuelle system-/admin-dialoger. Installér iOS-platformen og en iPhone-simulator, hvis Xcode beder om det. Du behøver ikke xtool, WSL, SideStore, Anisette eller en separat iOS MCP.
3. I Xcode → Settings → Locations: vælg den installerede Xcode under Command Line Tools. Kontrollér i Terminal:

```bash
sw_vers
xcode-select -p
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-version
xcrun simctl list devices available
git --version
```

Hvis flere Xcode-versioner er installeret, kan du vælge den korrekte i Xcode Settings. Hvis Terminal kun peger på CommandLineTools, skal du vælge den fulde Xcode-installation; kør kun administratorhandlinger, hvis du selv godkender dem. Sænk ikke automatisk deployment target for at få en ældre Mac til at virke.

## 3. Hent kildekoden

Denne offentlige kildekodekopi kan klones uden et GitHub-login. Offentlig læseadgang er ikke automatisk skriverettighed.

```bash
mkdir -p ~/Developer
cd ~/Developer
git clone https://github.com/MoelGaming/Use-public.git
cd Use-public
git status
git log -1 --oneline
git switch -c native-validation
open Use.xcodeproj
```

Brug den lokale branch `native-validation`. Hvis du allerede har klonet repoet, må du ikke overskrive ucommittet arbejde; bed din Dot om at inspicere checkoutet. Arbejd aldrig direkte på main. Push, PR og merge kræver din aftale med repoets ejer.

## 4. Første build og simulator

Start med simulatoren; du behøver **ikke** din brors Apple ID, certifikater, provisioning-profiler eller private signeringsnøgler.

1. Åbn `Use.xcodeproj`. Vælg scheme **Use** og en installeret iPhone-simulator, der kan køre iOS 26.5+.
2. Tryk Cmd+B (build) og derefter Cmd+R (run). Xcode vil tilbyde at downloade et manglende simulator-runtime.
3. Inspicér de præcise destinationsnavne og ID'er før kommandoer. Disse kommandoer er skabeloner, ikke allerede udførte tests:

```bash
xcodebuild -list -project Use.xcodeproj
xcodebuild -showdestinations -project Use.xcodeproj -scheme Use
xcrun simctl list devices available
# Erstat værdien med et rigtigt iPhone-simulator-ID fra outputtet:
SIM_ID="INDSAET_SIMULATOR_UUID"
xcodebuild -project Use.xcodeproj -scheme Use -destination "id=$SIM_ID" -configuration Debug build CODE_SIGNING_ALLOWED=NO
xcodebuild -project Use.xcodeproj -scheme Use -destination "id=$SIM_ID" -parallel-testing-enabled NO -only-testing:UseTests test CODE_SIGNING_ALLOWED=NO
xcodebuild -project Use.xcodeproj -scheme Use -destination "id=$SIM_ID" -parallel-testing-enabled NO -only-testing:UseUITests test CODE_SIGNING_ALLOWED=NO
```

Gentag den fulde UI-suite en anden gang. Testlauncheren er designet til DEBUG-simulator, in-memory database og mocked kamera/notifikationer. Brug ikke en fysisk telefon som testfixture. Hvis simulatoren kræver lokal ad-hoc signing eller andre Xcode-indstillinger, lad Xcode konfigurere simulatoren; skift ikke til en anden persons Apple-team.

Den vigtigste native migrationskontrol køres separat:
```bash
xcodebuild -project Use.xcodeproj -scheme Use -destination "id=$SIM_ID" -parallel-testing-enabled NO -only-testing:UseTests/UndoMigrationProofTests test CODE_SIGNING_ALLOWED=NO
```

Den er test-only og skal kun åbne/gendanne kopier af syntetiske V1-fixtures. En fejl betyder, at produktionsmigreringen stadig er blokeret. Slet aldrig en persons eksisterende app eller database for at få testen til at gå igennem.

## 5. Installér testen på din egen iPhone

Når simulator og native tests er i orden, kan du bruge din egen Apple-konto:

1. Åbn Xcode → Settings → Accounts og tilføj din Apple-konto. Vælg dit eget Personal Team / udviklerteam i projektet under Signing & Capabilities. Automatisk signering kan oprette en udviklingsprofil; accepter de relevante kontohandlinger selv.
2. Brug et **unikt bundle ID** under dit eget team til en separat testinstallation, så du ikke overskriver en eksisterende installation. Tilpas også test-targets efter behov. Skal det oprindelige bundle ID deles med andre eller bruges til App Store, aftal det med ejeren først. Hold personlige signing-indstillinger lokale, og commit aldrig din private nøgle eller profil. URL-scheme og fremtidige widgets skal eventuelt tilpasses senere; de er endnu ikke aktiveret.
3. Tilslut din iPhone med USB, accepter Trust på telefonen og aktivér Developer Mode i Indstillinger → Anonymitet og sikkerhed, hvis iOS anmoder om det. Vælg telefonen som destination og tryk Cmd+R. iPhone skal opfylde appens minimum iOS 26.5. Følg [Apples officielle vejledning](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices).
4. Brug dummyvarer til accepttesten. Ingen krav om at slette appen, deaktivere kodelås eller bruge en anden persons konto. Test kamera, OCR-bekræftelse, manual fallback, dagligvarer, backup/restore, reminders og tilgængelighed samlet efter [RELEASE_ACCEPTANCE.md](RELEASE_ACCEPTANCE.md). TestFlight og yderligere capabilities kræver separat afklaring af team og konto; en gratis Personal Team-installation er ikke en permanent distribution.

## 6. Næste udviklingsopgaver i rækkefølge

1. Genskab build på den kompatible Mac og rapportér reelle logfiler (redaktér personlige oplysninger).
2. Ret native kompilerings- og testfejl uden at sænke kvalitet eller fjerne tests. Kør native unit tests og hele UI-suiten to gange.
3. Kør UndoMigrationProofTests. Valider også en fixture fra den faktisk tidligere version. Først når dette er bevist, integrér V2-migration og komplet metadata-undo, recovery og kompatibilitet med backup.
4. Afprøv core-flows på en rigtig iPhone med syntetisk inventar.
5. Native systemintegration: læs [SYSTEM_INTEGRATION_M9.md](SYSTEM_INTEGRATION_M9.md) og [NativeIntegrationCandidates/README.md](../NativeIntegrationCandidates/README.md). Brug de dormant generiske navigation-widgets/Control-kandidater. Aktivering, egen signing og native scene-/authentication-tests er gates. LockedCameraCapture er endnu ikke implementeret som live extension; ingen appgruppe eller adgang til almindeligt inventar/netværk i låst tilstand.
6. Evaluér den samlede releasecheckliste. Vis status og testresultater – ikke en uverificeret udgivelse.

## 7. Prompt, du kan kopiere direkte til din egen Dot

> Jeg vil gerne have, at du overtager den videre udvikling af den native iOS-app Use sammen med mig. Repository: https://github.com/MoelGaming/Use-public. Udgangspunkt er den rensede kildekode på `main`; opret en separat lokal udviklingsbranch. Læs hele `docs/HANDOFF_MAC.md`, `AGENTS.md`, `docs/AI_INSTRUCTIONS.md`, `docs/ROADMAP.md`, `docs/QUALITY_AUDIT_2026-12-27.md`, `docs/RELEASE_ACCEPTANCE.md` samt relevante arkitektur-, privacy- og datamodeldokumenter.
>
> Jeg har en Mac. Hjælp mig først med at installere og konfigurere kompatibel Xcode med iOS 26.5+ SDK og simulator. Hvis du har adgang til min computer via min ChatGPT-app, brug den til normale lokale builds, tests og kildekoderettelser; hvis ikke, giv mig korte præcise terminalkommandoer. Brug Xcode direkte, ikke xtool, SideStore eller en ekstern signingserver. Jeg indtaster selv Apple-konto, administratorgodkendelser og enhedstrust, hvis det bliver nødvendigt. Arbejd i en separat lokal branch. Du må udføre almindelige lokale udviklings- og regressionstests uden at spørge hver gang; spørg ved credentials, destruktive handlinger, aktive databasemigreringer, signing/capabilities, installation på min telefon, betaling, push/PR/merge eller offentlig release. Brug dummydata og ingen rigtig database til destructive tests.
>
> Prioritér først et fungerende native simulator-build. Kør de native unit tests og hele isolerede UI-suiten to gange. 146 portable tests er tidligere bestået på Linux, men det er ikke bevis for iOS. Kør den separate UndoMigrationProofTests; gå først videre med aktiv V2 og komplet metadata-undo efter verificeret migrering på kopier. Afprøv derefter offline madstyring, kamera/manual fallback, reminders, grocery mode, backup/gendannelse og tilgængelighed. Klargør widgets/Controls og evt. LockedCameraCapture kun med faktisk Apple SDK, godkendt signing og autentificeret handoff. Bevar den godkendte UI, SwiftUI/SwiftData, offline-first og ingen konto/backend. Tilføj ikke ubegrænsede API-nøgler, og påstå ikke fødevaresikkerhed ud fra et datestimat.
>
> Ret bugs og opdatér roadmappet løbende, tilføj regressionstests, og rapportér præcise kommandoer og testresultater. Stop ikke efter en uforpligtende plan, men arbejd i begrænsede sikre trin. Hold mig orienteret ved reelt gennemførte milepæle og når du har brug for mig; saml fysisk iPhone-test til én samlet test. Ingen merge til main før konkret godkendelse og grønt native release gate.

## Officielle referencer

- [Xcode og Apple-platformkrav](https://developer.apple.com/xcode/system-requirements/)
- [Installation/download af Xcode](https://developer.apple.com/xcode/)
- [Xcode – simulator eller egen enhed](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)
- [Device Hub og Developer Mode](https://developer.apple.com/documentation/xcode/managing-your-simulated-and-physical-devices-in-device-hub/)
