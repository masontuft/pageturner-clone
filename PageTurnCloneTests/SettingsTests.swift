import XCTest
@testable import PageTurnClone

/// Saved gesture choices and the wink swap.
final class SettingsTests: XCTestCase {

    func testDefaultsToWinkAndRemembersChoices() {
        let settings: GestureSettings = .isolated()
        XCTAssertEqual(settings.mode, .wink)
        XCTAssertFalse(settings.isWinkSwapped)

        let tracker: FaceTracker = FaceTracker(settings: settings)
        tracker.gestureMode = .mouth
        tracker.isWinkSwapped = true

        let relaunched: FaceTracker = FaceTracker(settings: settings)
        XCTAssertEqual(relaunched.gestureMode, .mouth)
        XCTAssertTrue(relaunched.isWinkSwapped)
    }

    func testSwapReversesWinks() {
        let tracker: FaceTracker = FaceTracker(settings: .isolated())
        tracker.isWinkSwapped = true
        XCTAssertEqual(detect(.winkRight, with: tracker), .previousPage)
    }

    func testSwapLeavesMouthShiftsAlone() {
        let tracker: FaceTracker = FaceTracker(settings: .isolated())
        tracker.gestureMode = .mouth
        tracker.isWinkSwapped = true
        XCTAssertEqual(detect(.mouthRight, with: tracker), .nextPage)
    }

    private func detect(_ gesture: SimulatedGesture, with tracker: FaceTracker) -> PageTurnGesture? {
        for frame in gesture.frames {
            tracker.process(frame.reading, at: Date(timeIntervalSinceReferenceDate: frame.offset))
        }
        return tracker.lastGesture
    }
}

extension GestureSettings {
    /// A fresh, empty store, so tests never read or change the app's own.
    static func isolated() -> GestureSettings {
        let name: String = "Tests-\(UUID().uuidString)"
        return GestureSettings(defaults: UserDefaults(suiteName: name) ?? .standard)
    }
}
