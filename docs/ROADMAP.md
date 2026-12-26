# Roadmap

What is being built, what comes after, and what was set aside on purpose.

## Now: Phase 1, the PDF Viewer

All four segments are built. Still to do: try it on the iPad.

1. Style foundation: recorded choices and color tokens.
2. Reader: import a PDF, show it, remember the last page. One page in portrait, two in landscape.
3. Controls: wink and mouth gestures, edge taps, a face-lost warning, and a page-turn cue.
4. Settings: gesture choice, swapping which eye goes forward, and a link to the debug screen.

## Built after Phase 1

- **Sensitivity slider.** Built. It helped on the iPad.
- **Hold time slider and wink calibration.** Built on `feat/wink-calibration`: sensitivity now moves only the thresholds, a second slider moves only the hold time (0.05 to 0.25 s), and Calibrate Winks sets both from three winks per eye. The 70% and 60% margins in `WinkCalibrator.Tuning` are first guesses. Still to do: try calibration on the iPad with real winks and tune the margins.

- **External beta readiness.** Built: first-launch setup, guidance for every reason a gesture can fail, swipes, opening PDFs from the share sheet, and external TestFlight uploads.

## Deferred from Phase 1

- **Resting value fix.** A resting value that jumps up by more than `restBand`, for example when the eyelids drop while looking down, is never learned. Handle with wink tuning.

## Phase 2: Library

- Recent files.
- Bookmarks, by document and page.
- Set lists: ordered documents for a gig or practice session.
- Storage in SwiftData.

## Phase 3: Extras, Only If Wanted

- PencilKit annotation, saved per page.
- Webpages in a `WKWebView`.
- Continuous scroll mode.
- Bluetooth pedal support.

## Open Items

- Tune the dark room limits in `LightMonitor` at a real music stand. They are first guesses.
- Confirm on the iPad: mouth direction, face-lost state, and which page each wink gives.
- `testBlinkDoesNotTurnPage` holds for less than the hold time, so it does not exercise the one-eye rule.
- From April 2027, TestFlight uploads need the iOS 27 SDK (Xcode 27).
