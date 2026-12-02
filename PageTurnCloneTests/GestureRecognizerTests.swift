import XCTest
@testable import PageTurnClone

/// Scripted number sequences for the gesture recognizer. No camera, no
/// ARKit, just numbers fed at 60 frames per second with explicit times.
final class GestureRecognizerTests: XCTestCase {

    private func sample(
        eyeBlinkLeft: Float = 0.1,
        eyeBlinkRight: Float = 0.1,
        mouthLeft: Float = 0,
        mouthRight: Float = 0
    ) -> BlendShapeReading {
        BlendShapeReading(
            mouthLeft: mouthLeft,
            mouthRight: mouthRight,
            eyeBlinkLeft: eyeBlinkLeft,
            eyeBlinkRight: eyeBlinkRight
        )
    }

    /// Feed one sample every 1/60 s for `seconds` of simulated time,
    /// starting at `start`, and collect every gesture the recognizer emits.
    private func run(
        recognizer: inout GestureRecognizer,
        from start: Date,
        seconds: TimeInterval,
        sample: BlendShapeReading
    ) -> [PageTurnGesture] {
        var events: [PageTurnGesture] = []
        var time = start
        let end = start.addingTimeInterval(seconds)
        while time <= end {
            if let event = recognizer.update(with: sample, at: time) {
                events.append(event)
            }
            time = time.addingTimeInterval(1.0 / 60.0)
        }
        return events
    }

    /// Rest the face for `seconds`, then hold `sample` for `holdSeconds`,
    /// and return every gesture emitted across both parts.
    private func restThenHold(
        recognizer: inout GestureRecognizer,
        restSeconds: TimeInterval = 1.0,
        holdSeconds: TimeInterval = 0.5,
        sample: BlendShapeReading
    ) -> [PageTurnGesture] {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        var events = run(recognizer: &recognizer, from: start, seconds: restSeconds, sample: self.sample())
        let holdStart = start.addingTimeInterval(restSeconds)
        events += run(recognizer: &recognizer, from: holdStart, seconds: holdSeconds, sample: sample)
        return events
    }

    func testBlinkDoesNotTurnPage() {
        var recognizer = GestureRecognizer()
        // Both eyes close together, the way a normal blink does.
        let events = restThenHold(
            recognizer: &recognizer,
            holdSeconds: 0.12,
            sample: sample(eyeBlinkLeft: 0.8, eyeBlinkRight: 0.8)
        )
        XCTAssertTrue(events.isEmpty, "A blink with both eyes must not turn a page.")
    }

    func testRightWinkTurnsNextPage() {
        var recognizer = GestureRecognizer()
        let events = restThenHold(
            recognizer: &recognizer,
            sample: sample(eyeBlinkLeft: 0.1, eyeBlinkRight: 0.85)
        )
        XCTAssertEqual(events, [.nextPage])
    }

    func testLeftWinkTurnsPreviousPage() {
        var recognizer = GestureRecognizer()
        let events = restThenHold(
            recognizer: &recognizer,
            sample: sample(eyeBlinkLeft: 0.85, eyeBlinkRight: 0.1)
        )
        XCTAssertEqual(events, [.previousPage])
    }

    func testMouthRightTurnsNextPage() {
        var recognizer = GestureRecognizer()
        let events = restThenHold(
            recognizer: &recognizer,
            sample: sample(mouthLeft: 0.05, mouthRight: 0.8)
        )
        XCTAssertEqual(events, [.nextPage])
    }

    func testMouthLeftTurnsPreviousPage() {
        var recognizer = GestureRecognizer()
        let events = restThenHold(
            recognizer: &recognizer,
            sample: sample(mouthLeft: 0.8, mouthRight: 0.05)
        )
        XCTAssertEqual(events, [.previousPage])
    }

    func testShortWinkBelowHoldDoesNotFire() {
        var recognizer = GestureRecognizer()
        // Held 0.1 s, below the 0.15 s hold requirement.
        let events = restThenHold(
            recognizer: &recognizer,
            holdSeconds: 0.1,
            sample: sample(eyeBlinkLeft: 0.1, eyeBlinkRight: 0.85)
        )
        XCTAssertTrue(events.isEmpty, "A wink shorter than the hold time must not fire.")
    }

    func testHeldWinkFiresOnlyOnce() {
        var recognizer = GestureRecognizer()
        // One wink held for 2 s. The re-arm rule means one event, not many.
        let events = restThenHold(
            recognizer: &recognizer,
            holdSeconds: 2.0,
            sample: sample(eyeBlinkLeft: 0.1, eyeBlinkRight: 0.85)
        )
        XCTAssertEqual(events, [.nextPage])
    }

    func testSecondWinkDuringCooldownDoesNotFire() {
        var recognizer = GestureRecognizer()
        let start = Date(timeIntervalSinceReferenceDate: 0)
        var events = run(recognizer: &recognizer, from: start, seconds: 1.0, sample: sample())
        // First wink, fires after the 0.15 s hold.
        events += run(
            recognizer: &recognizer,
            from: start.addingTimeInterval(1.0),
            seconds: 0.3,
            sample: sample(eyeBlinkLeft: 0.1, eyeBlinkRight: 0.85)
        )
        // Rest briefly, then a second wink inside the 0.8 s cooldown.
        events += run(
            recognizer: &recognizer,
            from: start.addingTimeInterval(1.3),
            seconds: 0.1,
            sample: sample()
        )
        events += run(
            recognizer: &recognizer,
            from: start.addingTimeInterval(1.4),
            seconds: 0.3,
            sample: sample(eyeBlinkLeft: 0.1, eyeBlinkRight: 0.85)
        )
        XCTAssertEqual(events, [.nextPage], "A second wink inside the cooldown must not fire.")
    }

    func testBaselineAdaptsToRestingBlink() {
        var recognizer = GestureRecognizer()
        let start = Date(timeIntervalSinceReferenceDate: 0)
        // Rest for 4 s with both eyes half closed, so the baseline learns 0.3.
        _ = run(recognizer: &recognizer, from: start, seconds: 4.0, sample: sample(eyeBlinkLeft: 0.3, eyeBlinkRight: 0.3))
        // A wink to 0.7 is only 0.4 above that resting level, and it must fire.
        let events = run(
            recognizer: &recognizer,
            from: start.addingTimeInterval(4.0),
            seconds: 0.5,
            sample: sample(eyeBlinkLeft: 0.3, eyeBlinkRight: 0.7)
        )
        XCTAssertEqual(events, [.nextPage])
    }

    func testMouthModeIgnoresWinks() {
        var recognizer = GestureRecognizer()
        recognizer.mode = .mouth
        let events = restThenHold(
            recognizer: &recognizer,
            sample: sample(eyeBlinkLeft: 0.1, eyeBlinkRight: 0.85)
        )
        XCTAssertTrue(events.isEmpty, "Wink mode off means a wink must not fire.")
    }

    func testWinkModeIgnoresMouthShifts() {
        var recognizer = GestureRecognizer()
        recognizer.mode = .wink
        let events = restThenHold(
            recognizer: &recognizer,
            sample: sample(mouthLeft: 0.05, mouthRight: 0.8)
        )
        XCTAssertTrue(events.isEmpty, "Mouth mode off means a mouth shift must not fire.")
    }

    // MARK: - Sensitivity and duration

    /// Rest, then hold `sample`, at the given slider positions.
    private func events(
        atSensitivity sensitivity: Float = GestureSensitivity.standard,
        duration: Float = GestureSensitivity.standard,
        holdSeconds: TimeInterval = 0.5,
        sample: BlendShapeReading
    ) -> [PageTurnGesture] {
        var recognizer = GestureRecognizer()
        recognizer.sensitivity = sensitivity
        recognizer.durationSensitivity = duration
        return restThenHold(recognizer: &recognizer, holdSeconds: holdSeconds, sample: sample)
    }

    func testStandardSlidersLeaveConfigurationUnchanged() {
        let base = GestureRecognizer.Configuration()
        let adjusted = base.adjusted(
            forSensitivity: GestureSensitivity.standard,
            durationSensitivity: GestureSensitivity.standard
        )
        XCTAssertEqual(adjusted.winkThresholdAboveBaseline, base.winkThresholdAboveBaseline)
        XCTAssertEqual(adjusted.winkAsymmetryThreshold, base.winkAsymmetryThreshold)
        XCTAssertEqual(adjusted.mouthThresholdAboveBaseline, base.mouthThresholdAboveBaseline)
        XCTAssertEqual(adjusted.mouthAsymmetryThreshold, base.mouthAsymmetryThreshold)
        XCTAssertEqual(adjusted.holdDuration, base.holdDuration)
    }

    func testSensitivityMovesOnlyTheThresholds() {
        let base = GestureRecognizer.Configuration()
        let low = base.adjusted(forSensitivity: 0, durationSensitivity: GestureSensitivity.standard)
        let high = base.adjusted(forSensitivity: 1, durationSensitivity: GestureSensitivity.standard)
        XCTAssertEqual(low.winkThresholdAboveBaseline, 0.4375, accuracy: 0.0001)
        XCTAssertEqual(high.winkThresholdAboveBaseline, 0.2625, accuracy: 0.0001)
        XCTAssertEqual(low.holdDuration, base.holdDuration, "Sensitivity must not change the hold time.")
        XCTAssertEqual(high.holdDuration, base.holdDuration)
        XCTAssertEqual(high.cooldown, base.cooldown, "Cooldown guards double turns, so it never moves.")
    }

    func testDurationMovesOnlyTheHoldTime() {
        let base = GestureRecognizer.Configuration()
        let low = base.adjusted(forSensitivity: GestureSensitivity.standard, durationSensitivity: 0)
        let high = base.adjusted(forSensitivity: GestureSensitivity.standard, durationSensitivity: 1)
        XCTAssertEqual(low.holdDuration, 0.25, accuracy: 0.0001)
        XCTAssertEqual(high.holdDuration, 0.05, accuracy: 0.0001)
        XCTAssertEqual(low.winkThresholdAboveBaseline, base.winkThresholdAboveBaseline)
        XCTAssertEqual(high.mouthAsymmetryThreshold, base.mouthAsymmetryThreshold)
    }

    func testOutOfRangeSlidersAreClamped() {
        let base = GestureRecognizer.Configuration()
        XCTAssertEqual(
            base.adjusted(forSensitivity: 5, durationSensitivity: 5).holdDuration,
            base.adjusted(forSensitivity: 1, durationSensitivity: 1).holdDuration
        )
        XCTAssertEqual(
            base.adjusted(forSensitivity: -5, durationSensitivity: -5).winkThresholdAboveBaseline,
            base.adjusted(forSensitivity: 0, durationSensitivity: 0).winkThresholdAboveBaseline
        )
    }

    func testMarginalWinkOnlyFiresAtHighSensitivity() {
        // Right eye 0.30 above rest and 0.30 ahead of the other eye. That
        // misses the standard 0.35 rise but clears the high setting's 0.26.
        let marginal = sample(eyeBlinkLeft: 0.1, eyeBlinkRight: 0.4)
        XCTAssertEqual(events(atSensitivity: 1, sample: marginal), [.nextPage])
        XCTAssertTrue(events(sample: marginal).isEmpty)
        XCTAssertTrue(events(atSensitivity: 0, sample: marginal).isEmpty)
        XCTAssertTrue(events(duration: 1, sample: marginal).isEmpty, "Duration must not lower the threshold.")
    }

    func testMarginalMouthShiftOnlyFiresAtHighSensitivity() {
        let marginal = sample(mouthLeft: 0, mouthRight: 0.3)
        XCTAssertEqual(events(atSensitivity: 1, sample: marginal), [.nextPage])
        XCTAssertTrue(events(sample: marginal).isEmpty)
    }

    func testStrongWinkFiresAtEverySliderPosition() {
        let strong = sample(eyeBlinkLeft: 0.1, eyeBlinkRight: 0.85)
        for position: Float in [0, 0.25, 0.5, 0.75, 1] {
            XCTAssertEqual(events(atSensitivity: position, duration: position, sample: strong), [.nextPage], "Position \(position)")
        }
    }

    func testBlinkNeverFiresAtAnySliderPosition() {
        // Both eyes close together, so the gap is zero whatever the setting.
        let blink = sample(eyeBlinkLeft: 0.8, eyeBlinkRight: 0.8)
        for position: Float in [0, 0.5, 1] {
            XCTAssertTrue(events(atSensitivity: position, duration: position, sample: blink).isEmpty, "Position \(position)")
        }
    }

    func testShorterHoldOnlyFiresAtHighDuration() {
        // Held 0.12 s: past a 0.10 s hold, short of standard's 0.15 s.
        let strong = sample(eyeBlinkLeft: 0.1, eyeBlinkRight: 0.85)
        XCTAssertEqual(events(duration: 1, holdSeconds: 0.12, sample: strong), [.nextPage])
        XCTAssertTrue(events(holdSeconds: 0.12, sample: strong).isEmpty)
        XCTAssertTrue(events(atSensitivity: 1, holdSeconds: 0.12, sample: strong).isEmpty, "Sensitivity must not shorten the hold.")
    }

    func testVeryShortWinkFiresAtTheTopOfTheDurationRange() {
        // The widened range reaches a 0.05 s hold, below the old 0.10 s floor.
        let strong = sample(eyeBlinkLeft: 0.1, eyeBlinkRight: 0.85)
        XCTAssertEqual(events(duration: 1, holdSeconds: 0.07, sample: strong), [.nextPage])
        XCTAssertTrue(events(duration: 0.75, holdSeconds: 0.07, sample: strong).isEmpty)
    }

    func testHighSlidersStillFireOncePerWink() {
        let strong = sample(eyeBlinkLeft: 0.1, eyeBlinkRight: 0.85)
        XCTAssertEqual(events(atSensitivity: 1, duration: 1, holdSeconds: 2.0, sample: strong), [.nextPage])
    }
}
