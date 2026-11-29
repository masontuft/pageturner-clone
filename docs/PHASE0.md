# Phase 0: prove the camera sees your face

Phase 0 is the ARKit test harness. It exists to de-risk the whole project in one afternoon: confirm the front camera reports blend shape values on Mason's device, and confirm the gesture detector turns those numbers into page turn events without false fires.

## What is in this phase

- An ARKit session with `ARFaceTrackingConfiguration`, one tracked face.
- A live debug screen showing ten blend shape values as numbers and bars, each with its resting baseline.
- A pure-logic gesture recognizer with a resting-baseline tracker, a hold requirement, and a cooldown. Wired to the debug screen, so a detected gesture shows as Last Gesture.
- A gesture mode picker: Mouth, Wink, or Both.
- A clear message on devices that cannot run face tracking.
- Unit tests for the recognizer with scripted blink, wink, and mouth-shift sequences.

## What is not in this phase

- No PDF viewer. That is Phase 1.
- No file list, bookmarks, or set lists. Phase 2.
- No PencilKit annotation, no webpages. Phase 3.
- No settings persistence. The gesture mode resets each launch.

## How to verify

1. Run on a real device with an A12 Bionic chip or newer. Face ID is not required. The simulator has no face tracking, so it shows the debug screen with Simulated Gestures buttons that feed made-up values to the detector. That checks the logic, not your face.
2. Face the camera. Tracking Status should say Face Detected and the values should move as you move your face.
3. Push your lips right and hold for a beat. Last Gesture should say Next Page. Push them left for Previous Page.
4. Switch to Wink mode. Wink one eye and hold. Right wink is Next Page, left wink is Previous Page.
5. Blink normally. Nothing should happen. A blink moves both eyes together, and the detector ignores it.
6. Run the tests with Cmd-U. All tests pass with no camera.

## Tuning

The starting thresholds come from the MusicTools dev note in the build guide: a wink needs one eye 0.35 above its own resting level and 0.25 more than the other eye, held 150 ms, with an 800 ms cooldown after a fire. Mouth shifts use the same 0.35 threshold with a 0.2 asymmetry rule.

If gestures feel twitchy, raise the thresholds in `GestureRecognizer.Configuration`. If they feel unresponsive, lower them. Watch the rest numbers on screen while you sit at your normal reading distance: the camera is usually below and to one side of your face at a music stand, which changes every baseline, and that is exactly what the baseline tracker is for.

If the values barely move at all, check the obvious things first: face in frame, good light, camera lens clean, and the device held steady.
