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

    func testDurationDefaultsToStandardAndIsRemembered() {
        let settings: GestureSettings = .isolated()
        XCTAssertEqual(settings.durationSensitivity, GestureSensitivity.standard)
        settings.durationSensitivity = 0
        XCTAssertEqual(settings.durationSensitivity, 0, "Zero is the lowest setting, not a missing value.")
        settings.durationSensitivity = 9
        XCTAssertEqual(settings.durationSensitivity, 1)
    }

    func testSavedSensitivityKeepsItsHoldTimeAfterTheSplit() {
        // Before the split, sensitivity 1 meant a 0.10 s hold and 0 meant 0.20 s.
        for (oldSensitivity, expectedHold): (Float, Double) in [(1, 0.10), (0.5, 0.15), (0, 0.20), (0.8, 0.12)] {
            let name: String = "Tests-\(UUID().uuidString)"
            let defaults: UserDefaults = UserDefaults(suiteName: name) ?? .standard
            defaults.set(oldSensitivity, forKey: "gestureSensitivity")

            let settings: GestureSettings = GestureSettings(defaults: defaults)
            let hold: Double = GestureRecognizer.Configuration()
                .adjusted(forSensitivity: settings.sensitivity, durationSensitivity: settings.durationSensitivity)
                .holdDuration
            XCTAssertEqual(hold, expectedHold, accuracy: 0.0001, "Old sensitivity \(oldSensitivity)")
            XCTAssertEqual(settings.sensitivity, oldSensitivity, "The threshold slider keeps its value.")
        }
    }

    func testMigrationRunsOnlyOnce() {
        let name: String = "Tests-\(UUID().uuidString)"
        let defaults: UserDefaults = UserDefaults(suiteName: name) ?? .standard
        defaults.set(Float(1), forKey: "gestureSensitivity")
        let first: GestureSettings = GestureSettings(defaults: defaults)
        XCTAssertEqual(first.durationSensitivity, 0.75, accuracy: 0.0001)

        first.durationSensitivity = 0.2
        first.sensitivity = 0.1
        let relaunched: GestureSettings = GestureSettings(defaults: defaults)
        XCTAssertEqual(relaunched.durationSensitivity, 0.2, accuracy: 0.0001, "A later change must not be overwritten.")
    }

    func testFreshInstallStartsBothSlidersAtStandard() {
        let settings: GestureSettings = .isolated()
        XCTAssertEqual(settings.sensitivity, GestureSensitivity.standard)
        XCTAssertEqual(settings.durationSensitivity, GestureSensitivity.standard)
    }

    func testTrackerRemembersDurationAndUsesIt() {
        let settings: GestureSettings = .isolated()
        let tracker: FaceTracker = FaceTracker(settings: settings)
        // A strong wink held 0.1 s is too short at standard, which needs 0.15 s.
        XCTAssertNil(detect(shortRightWink, with: tracker))

        tracker.gestureDurationSensitivity = 1
        let relaunched: FaceTracker = FaceTracker(settings: settings)
        XCTAssertEqual(relaunched.gestureDurationSensitivity, 1)
        XCTAssertEqual(detect(shortRightWink, with: relaunched), .nextPage)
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

    /// Half a second of rest, then a strong right wink held 0.1 s, then rest.
    private var shortRightWink: [SimulatedFrame] {
        (0..<66).map { (index: Int) -> SimulatedFrame in
            let isWinking: Bool = index >= 30 && index < 36
            return SimulatedFrame(
                offset: TimeInterval(index) / 60.0,
                reading: BlendShapeReading(eyeBlinkLeft: 0.1, eyeBlinkRight: isWinking ? 0.85 : 0.1)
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
