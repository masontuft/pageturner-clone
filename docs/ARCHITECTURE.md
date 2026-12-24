# Architecture file before features

Written on day one, before generating features, per the project-architecture-file skill. Records the choices, names only. The style rules themselves live in the skills, not here.

## App pattern

SwiftUI with an ObservableObject session layer. Views are functions of state. `FaceTracker` owns the ARKit session and publishes plain numbers. `GestureRecognizer` is pure logic with no ARKit dependency. `FaceGuidance` is pure logic too: it turns camera permission, session problems, light, and face loss into the one message the reader shows. Views never touch ARKit directly. This is the same split React developers know: state lives in one place, views render it.

## Stack

- Language: Swift 5, SwiftUI for the app shell.
- Face tracking: ARKit, `ARFaceTrackingConfiguration`, one tracked face.
- PDF viewing (Phase 1): PDFKit, `PDFView` and `PDFDocument`.
- Webpages (Phase 3): `WKWebView`.
- File list and set lists (Phase 2): SwiftData, plus `UIDocumentPickerViewController` for imports.
- Annotation (Phase 3): PencilKit, `PKCanvasView` overlaid on the PDF page.
- Tests: XCTest. The recognizer is tested with scripted number sequences, no camera.
- No StoreKit. Personal tool, no paywall.

## UI style

- Base style: futuristic. Glass on floating controls only, with a solid fallback for reduced transparency. Messages sit on solid panels. Sheet music is never behind glass.
- Palette: health, light and dark, following the system appearance. Tokens in `PageTurnClone/DesignTokens.swift`.
- Type: the system font (SF Pro) with Dynamic Type.
- `ui-design-mobile` applies to every screen.
- Headings follow typography-modified-chicago-case.

## Deployment

- Signed with Mason's paid Apple Developer account and installed through TestFlight, for internal and external testers. No public App Store release unless Mason decides otherwise later.
- Deployment target iOS 17.0, iPhone and iPad. PageTurn itself requires iOS 26, but ARKit face tracking exists since iOS 11, so 17.0 covers far more devices.
- Bundle identifier: `com.masontuft.PageTurnClone`. Change it in Xcode if it collides with anything.

## Rules

- Any time a major feature is added, there needs to be a test file associated.
- Work on a branch off `main`, open a pull request into `main`, never commit directly to `main`. Mason reviews and merges.
- After each segment of work, append a ledger entry in `ledger/`.

## Open questions

- Which device will Mason mainly use: iPhone or iPad?
- PDF-only for v1, or EPUBs too?
- Personal tool only, or App Store eventually?

Phase 1 answers: wink is the default gesture. See `docs/ROADMAP.md` for the plan.
