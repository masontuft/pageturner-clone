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

    func testSensitivityDefaultsToStandardAndIsRemembered() {
        let settings: GestureSettings = .isolated()
        XCTAssertEqual(settings.sensitivity, GestureSensitivity.standard)

        settings.sensitivity = 0
        XCTAssertEqual(settings.sensitivity, 0, "Zero is the lowest setting, not a missing value.")

        settings.sensitivity = 0.8
        XCTAssertEqual(settings.sensitivity, 0.8, accuracy: 0.0001)
    }

    func testSavedSensitivityIsClamped() {
        let settings: GestureSettings = .isolated()
        settings.sensitivity = 7
        XCTAssertEqual(settings.sensitivity, 1)
        settings.defaults.set(Float(-3), forKey: "gestureSensitivity")
        XCTAssertEqual(settings.sensitivity, 0)
    }

    func testTrackerRemembersSensitivityAndUsesIt() {
        let settings: GestureSettings = .isolated()
        let tracker: FaceTracker = FaceTracker(settings: settings)
        XCTAssertEqual(tracker.gestureSensitivity, GestureSensitivity.standard)
        // A wink 0.30 above rest misses at standard.
        XCTAssertNil(detect(marginalRightWink, with: tracker))

        tracker.gestureSensitivity = 1
        let relaunched: FaceTracker = FaceTracker(settings: settings)
        XCTAssertEqual(relaunched.gestureSensitivity, 1)
        XCTAssertEqual(detect(marginalRightWink, with: relaunched), .nextPage)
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

    /// Half a second of rest, then half a second of a right wink only 0.30
    /// above rest, at 60 frames per second.
    private var marginalRightWink: [SimulatedFrame] {
        (0..<60).map { (index: Int) -> SimulatedFrame in
            let isWinking: Bool = index >= 30
            return SimulatedFrame(
                offset: TimeInterval(index) / 60.0,
                reading: BlendShapeReading(eyeBlinkLeft: 0.1, eyeBlinkRight: isWinking ? 0.4 : 0.1)
            )
        }
    }

    private func detect(_ frames: [SimulatedFrame], with tracker: FaceTracker) -> PageTurnGesture? {
        for frame in frames {
            tracker.process(frame.reading, at: Date(timeIntervalSinceReferenceDate: frame.offset))
        }
        return tracker.lastGesture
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
