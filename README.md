# PageTurn Clone

A personal, free replacement for PageTurn, the hands-free sheet music turner. Open a PDF and turn pages with your face, no subscription, no pedal, no hands off the instrument.

This is a personal tool, not an App Store product. It costs nothing to run on your own devices.

## What it does

- Open a PDF from Files, or share one to Face Page Turner from another app. The app keeps one private copy and returns to your page.
- Wink your right eye for the next page and your left eye to go back. Mouth shifts and swapped eyes are in Settings.
- Swipe, or tap the page edges, whenever you would rather use a hand. Tap the middle to show or hide the controls.
- When a gesture cannot work, the screen says why: camera access off, room too dark, face out of view, camera in use by another app, or a device that cannot track a face.

## Privacy

Camera and face data are processed on the device while a score, Face Test, or Calibrate Winks is open, and are never recorded, saved, or sent anywhere. The app makes no network calls and has no accounts, analytics, or tracking. It saves only the last PDF, its name and page, and your gesture settings. The PDF copy is left out of backups.

## What you need

- A Mac with a current Xcode.
- An iPhone or iPad with Face ID (the TrueDepth camera), or any model with an A12 Bionic chip or newer. Older iPads on iOS 17, such as the 6th and 7th generation, open and turn pages by hand only.

## Open and run

1. Open `PageTurnClone.xcodeproj` in Xcode.
2. Select your iPhone or iPad as the run destination. In the simulator the app says face tracking is not supported and offers simulated gestures instead.
3. In Signing and Capabilities, pick your team.
4. Press Run. The first launch explains the gestures and the camera, then iOS asks for camera access.

## Settings and Face Test

- Tracking Status: Face Detected when your face is in frame, No Face in Frame when it is not.
- Last Gesture: the most recent page turn event, Next Page or Previous Page, and when it fired.
- Gesture Mode: Mouth, Wink, or Both. Wink is the default.
- Sensitivity: two sliders in Settings, saved between launches. Movement Sensitivity is how far an eye or the mouth must move, and Hold Time Sensitivity is how long it must be held. Raise movement if winks are missed, move hold time toward Short if quick winks are missed, and lower either if pages turn by accident. The middle of each is the standard setting.
- Calibrate Winks: in Settings, under Sensitivity. It asks for a rest and then three right winks and three left winks, measures how hard and how long you wink, and offers slider positions that make those winks register. It never makes gestures stricter than standard, and it changes nothing until you tap Use These Settings. In the simulator, a Play Simulated Calibration button stands in for the camera.
- Live Blend Shapes: ten values from 0 to 1, each with a bar and its resting baseline. The rest number is what the detector measures against, so watch it while you sit at your normal reading distance.
- Controls: Reset Baseline re-learns the resting values from your current face. Pause Tracking stops the camera session.

Try it: push your lips to the right and hold for a beat, and Last Gesture should say Next Page. Push them left for Previous Page. Or switch to Wink mode and wink one eye. A normal blink does nothing on purpose, both eyes move together, so it is ignored.

## Project layout

- `PageTurnClone/`: the app target. SwiftUI views plus the face tracking code.
  - `PageTurnCloneApp.swift`: app entry point.
  - `ReaderView.swift`: the main screen, the open PDF and its controls.
  - `ReaderModel.swift`, `ReaderLayout.swift`, `DocumentStore.swift`: page state, page arithmetic, and the saved copy.
  - `PDFPageView.swift`: PDFKit's view wrapped for SwiftUI.
  - `ReaderFaceInput.swift`: passes gestures, guidance, and page turn messages to the reader.
  - `SetupView.swift`: the first-launch screen.
  - `FaceGuidance.swift`: why gestures are not working, and the room light check. Pure logic.
  - `StatusViews.swift`: the solid message panels.
  - `CameraPermission.swift`: reads and asks for camera access.
  - `SettingsView.swift`, `GestureSettings.swift`: gesture choices, saved between launches.
  - `FaceTestView.swift`: starts and stops the camera for the debug screen.
  - `DebugView.swift`: the Phase 0 screen.
  - `FaceTracker.swift`: the ARKit session wrapper. The only app file that imports ARKit.
  - `BlendShapeReading.swift`: one frame of blend shape values, no ARKit types.
  - `SimulatedGesture.swift`: made-up frames behind the simulator buttons.
  - `WinkPeaks.swift`: highest wink values since the last reset, for tuning.
  - `GestureRecognizer.swift`: pure gesture logic, no ARKit dependency, fully unit tested.
- `PageTurnCloneTests/`: XCTest target. `GestureRecognizerTests.swift` runs scripted number sequences through the recognizer, no camera needed.
- `docs/ARCHITECTURE.md`: the architecture file, written on day one per the project-architecture-file skill.
- `docs/PHASE0.md`: what Phase 0 covers and how to verify it.
- `docs/ROADMAP.md`: what is being built, what comes next, and what was deferred.
- `skills/`: skill folders copied from the Skills repo. See `AGENTS.md`.
- `ledger/`: agent work log, per the ai-ledger-handoff skill.

## Try it in the simulator

The simulator cannot track a face, and the app says so. It also shows Simulated Gestures buttons: each one feeds scripted values to the real detector. A real device is still needed to check how well it reads your face.

## Run the tests

In Xcode, Product, Test, or press Cmd-U. The tests feed scripted blink, wink, and mouth-shift sequences into the recognizer and check it fires exactly when it should. No device or camera needed.

`.github/workflows/tests.yml` runs the same tests on iPhone and iPad simulators for every pull request, builds the unsigned device archive, and saves screenshots of the main screens.

## Skills used

Copied from masontuft/Skills, skill folders only, never the root README, AGENTS.md, or CLAUDE.md:

- `coding-style-preferences`: four-space indentation, no shorthand, camelCase variables, PascalCase classes.
- `typography-modified-chicago-case`: UI headings in Modified Chicago Case.
- `ui-design-foundations`: accessibility floors, semantic tokens, one-accent palette.
- `ui-design-mobile`: mobile-first layout, safe areas, Dynamic Type, 44 pt targets.
- `ui-style-futuristic`: the chosen base style.
- `project-architecture-file`: architecture file on day one, before features.
- `ai-ledger-handoff`: ledger entries after each segment of work.

## Open questions

These need Mason, not guesses. They are also in `docs/ARCHITECTURE.md`.

- Which device will you mainly use: iPhone or iPad?
- PDF-only for v1, or do you need EPUBs?
- Personal tool only, or App Store eventually?

## Full build guide

The step-by-step guide for the whole app lives outside this repo at `~/workspace/your_files/pageturn-clone-build-guide.md`.

## Releasing to TestFlight

`scripts/release.sh` archives from a clean, up-to-date `main` and uploads to TestFlight. It signs and uploads with an App Store Connect API key, not the Apple account saved in Xcode. Setup, once:

1. In App Store Connect, create a team API key and save the `.p8` file in `~/.appstoreconnect/private_keys/`.
2. Copy `.release.env.example` to `.release.env` and fill in the key path, key ID, issuer ID, and team ID. Git ignores that file and any `.p8`.

To release: bump `CFBundleVersion` in `PageTurnClone/Info.plist` in a pull request, merge it, then run `scripts/release.sh`. Add `--check` to run only the safety checks. The script stops on the first failure and never retries.

Builds upload without the internal-testing-only restriction, so they can go to external TestFlight groups. That restriction is permanent per build, which is why builds 1 to 6 can never go to external testers. The script prints the bundle ID it is about to upload: it must match App Information in App Store Connect.

