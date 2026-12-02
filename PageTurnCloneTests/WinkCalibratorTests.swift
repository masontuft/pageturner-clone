import XCTest
@testable import PageTurnClone

/// Scripted winks for the calibrator. No camera, just numbers at 60 frames
/// per second with explicit times, like the recognizer tests.
final class WinkCalibratorTests: XCTestCase {

    private let frameLength: TimeInterval = 1.0 / 60.0
    private let restingValue: Float = 0.1

    // MARK: - Scripting

    private func rest(seconds: TimeInterval) -> [BlendShapeReading] {
        let count: Int = Int((seconds / frameLength).rounded())
        return Array(repeating: BlendShapeReading(eyeBlinkLeft: restingValue, eyeBlinkRight: restingValue), count: count)
    }

    /// One wink: the eye ramps up, holds at `peak`, ramps down, then rests
    /// for 0.3 s. `plateau` is a number of frames.
    private func wink(
        _ eye: WinkCalibrator.Eye,
        peak: Float,
        plateau: Int = 18,
        ramp: Int = 3
    ) -> [BlendShapeReading] {
        var values: [Float] = []
        for index: Int in 1...ramp {
            values.append(restingValue + (peak - restingValue) * Float(index) / Float(ramp + 1))
        }
        values.append(contentsOf: Array(repeating: peak, count: plateau))
        for index: Int in stride(from: ramp, through: 1, by: -1) {
            values.append(restingValue + (peak - restingValue) * Float(index) / Float(ramp + 1))
        }
        var readings: [BlendShapeReading] = values.map { (value: Float) -> BlendShapeReading in
            eye == .right
                ? BlendShapeReading(eyeBlinkLeft: restingValue, eyeBlinkRight: value)
                : BlendShapeReading(eyeBlinkLeft: value, eyeBlinkRight: restingValue)
        }
        readings.append(contentsOf: rest(seconds: 0.3))
        return readings
    }

    private func run(
        _ readings: [BlendShapeReading],
        through calibrator: inout WinkCalibrator,
        time: inout TimeInterval
    ) {
        for reading in readings {
            calibrator.add(reading, at: Date(timeIntervalSinceReferenceDate: time))
            time += frameLength
        }
    }

    /// Rest, then right winks one to three, then left winks one to three,
    /// with the given peaks in that order.
    private func calibrated(
        peaks: [Float],
        plateau: Int = 18,
        ramp: Int = 3
    ) -> WinkCalibrator {
        var calibrator: WinkCalibrator = WinkCalibrator()
        var time: TimeInterval = 0
        run(rest(seconds: 1.2), through: &calibrator, time: &time)
        for (index, peak): (Int, Float) in peaks.enumerated() {
            let eye: WinkCalibrator.Eye = index < 3 ? .right : .left
            run(wink(eye, peak: peak, plateau: plateau, ramp: ramp), through: &calibrator, time: &time)
        }
        return calibrator
    }

    /// Does the real recognizer, set to these sliders, turn a page for this wink?
    private func recognizerFires(
        _ result: WinkCalibrator.Result,
        eye: WinkCalibrator.Eye,
        peak: Float,
        plateau: Int,
        ramp: Int = 3
    ) -> Bool {
        var recognizer: GestureRecognizer = GestureRecognizer()
        recognizer.mode = .wink
        recognizer.sensitivity = result.sensitivity
        recognizer.durationSensitivity = result.durationSensitivity
        var events: [PageTurnGesture] = []
        var time: TimeInterval = 0
        for reading in rest(seconds: 1.2) + wink(eye, peak: peak, plateau: plateau, ramp: ramp) {
            if let event: PageTurnGesture = recognizer.update(with: reading, at: Date(timeIntervalSinceReferenceDate: time)) {
                events.append(event)
            }
            time += frameLength
        }
        return events == [eye == .right ? .nextPage : .previousPage]
    }

    // MARK: - Flow

    func testFlowsFromRestingThroughSixWinks() throws {
        var calibrator: WinkCalibrator = WinkCalibrator()
        var time: TimeInterval = 0
        XCTAssertEqual(calibrator.phase, .resting)

        run(rest(seconds: 1.2), through: &calibrator, time: &time)
        XCTAssertEqual(calibrator.phase, .winking(WinkCalibrator.Step(eye: .right, number: 1)))

        for _ in 1...3 {
            run(wink(.right, peak: 0.9), through: &calibrator, time: &time)
        }
        XCTAssertEqual(calibrator.phase, .winking(WinkCalibrator.Step(eye: .left, number: 1)))
        XCTAssertEqual(calibrator.completedWinks, 3)

        for _ in 1...3 {
            run(wink(.left, peak: 0.9), through: &calibrator, time: &time)
        }
        XCTAssertEqual(calibrator.phase, .finished)
        XCTAssertEqual(calibrator.completedWinks, 6)
        XCTAssertNotNil(calibrator.result)
    }

    func testRestartClearsEverything() {
        var calibrator: WinkCalibrator = calibrated(peaks: [0.9, 0.9])
        XCTAssertEqual(calibrator.completedWinks, 2)
        calibrator.restart()
        XCTAssertEqual(calibrator.phase, .resting)
        XCTAssertEqual(calibrator.completedWinks, 0)
        XCTAssertNil(calibrator.result)
    }

    // MARK: - Results

    func testStrongWinksStayAtStandard() throws {
        let result: WinkCalibrator.Result = try XCTUnwrap(calibrated(peaks: [0.9, 0.9, 0.9, 0.9, 0.9, 0.9]).result)
        // Calibration never sets a slider stricter than standard.
        XCTAssertEqual(result.sensitivity, GestureSensitivity.standard)
        XCTAssertEqual(result.durationSensitivity, GestureSensitivity.standard)
        XCTAssertTrue(result.didFit)
        XCTAssertTrue(result.warnings.isEmpty)
        XCTAssertEqual(result.weakestRise, 0.8, accuracy: 0.001)
    }

    func testLightShortWinksLoosenBothSliders() throws {
        // Peak 0.4 is 0.3 above rest, short of the 0.35 standard threshold,
        // and 6 frames (0.1 s) at the top is short of the 0.15 s standard hold.
        let result: WinkCalibrator.Result = try XCTUnwrap(
            calibrated(peaks: [0.4, 0.4, 0.4, 0.4, 0.4, 0.4], plateau: 6).result
        )
        XCTAssertEqual(result.sensitivity, 1, "The thresholds must reach the highest setting.")
        XCTAssertGreaterThan(result.durationSensitivity, 0.8, "The hold must get much shorter.")
        XCTAssertLessThan(result.holdSeconds, 0.08)
        XCTAssertTrue(result.didFit)
        XCTAssertTrue(result.warnings.contains(.winksAreWeak))
        XCTAssertTrue(recognizerFires(result, eye: .right, peak: 0.4, plateau: 6))
        XCTAssertTrue(recognizerFires(result, eye: .left, peak: 0.4, plateau: 6))
    }

    func testTheWeakestWinkDecides() throws {
        let result: WinkCalibrator.Result = try XCTUnwrap(
            calibrated(peaks: [0.9, 0.9, 0.45, 0.9, 0.9, 0.9]).result
        )
        XCTAssertEqual(result.weakestRise, 0.35, accuracy: 0.001)
        XCTAssertGreaterThan(result.sensitivity, 0.9, "One light wink must pull the whole threshold down.")
        XCTAssertTrue(result.didFit)
        XCTAssertTrue(recognizerFires(result, eye: .right, peak: 0.45, plateau: 18))
        XCTAssertTrue(recognizerFires(result, eye: .right, peak: 0.9, plateau: 18))
    }

    func testWinksTooShortForAnySliderAreReported() throws {
        // One frame at the top: past the thresholds for about 0.03 s, below the
        // 0.05 s shortest hold the slider can reach.
        let result: WinkCalibrator.Result = try XCTUnwrap(
            calibrated(peaks: [0.9, 0.9, 0.9, 0.9, 0.9, 0.9], plateau: 1, ramp: 1).result
        )
        XCTAssertFalse(result.didFit)
        XCTAssertTrue(result.warnings.contains(.winksAreShort))
        XCTAssertTrue(result.warnings.contains(.couldNotFit))
    }

    func testAnyResultThatFitsReallyFires() throws {
        // Replaying through the real recognizer is the check, so a fit means it fires.
        for plateau: Int in [4, 6, 10, 24] {
            let result: WinkCalibrator.Result = try XCTUnwrap(
                calibrated(peaks: [0.7, 0.7, 0.7, 0.7, 0.7, 0.7], plateau: plateau).result
            )
            if result.didFit {
                XCTAssertTrue(recognizerFires(result, eye: .right, peak: 0.7, plateau: plateau), "Plateau \(plateau)")
                XCTAssertTrue(recognizerFires(result, eye: .left, peak: 0.7, plateau: plateau), "Plateau \(plateau)")
            }
        }
    }

    // MARK: - Things that must not count

    func testBlinkIsIgnored() {
        var calibrator: WinkCalibrator = WinkCalibrator()
        var time: TimeInterval = 0
        run(rest(seconds: 1.2), through: &calibrator, time: &time)
        let blink: [BlendShapeReading] = Array(
            repeating: BlendShapeReading(eyeBlinkLeft: 0.9, eyeBlinkRight: 0.9),
            count: 18
        ) + rest(seconds: 0.3)
        run(blink, through: &calibrator, time: &time)
        XCTAssertEqual(calibrator.completedWinks, 0)
        XCTAssertEqual(calibrator.lastNote, .blink)
        XCTAssertEqual(calibrator.phase, .winking(WinkCalibrator.Step(eye: .right, number: 1)))
    }

    func testWrongEyeIsIgnored() {
        var calibrator: WinkCalibrator = WinkCalibrator()
        var time: TimeInterval = 0
        run(rest(seconds: 1.2), through: &calibrator, time: &time)
        run(wink(.left, peak: 0.9), through: &calibrator, time: &time)
        XCTAssertEqual(calibrator.completedWinks, 0)
        XCTAssertEqual(calibrator.lastNote, .wrongEye)
    }

    func testSingleFrameSpikeIsIgnored() {
        var calibrator: WinkCalibrator = WinkCalibrator()
        var time: TimeInterval = 0
        run(rest(seconds: 1.2), through: &calibrator, time: &time)
        let spike: [BlendShapeReading] = [BlendShapeReading(eyeBlinkLeft: 0.1, eyeBlinkRight: 0.9)] + rest(seconds: 0.3)
        run(spike, through: &calibrator, time: &time)
        XCTAssertEqual(calibrator.completedWinks, 0)
        XCTAssertEqual(calibrator.lastNote, .tooBrief)
    }

    func testLightWinkIsIgnored() {
        var calibrator: WinkCalibrator = WinkCalibrator()
        var time: TimeInterval = 0
        run(rest(seconds: 1.2), through: &calibrator, time: &time)
        // 0.25 is 0.15 above rest: it starts, but never reaches a measurable peak.
        run(wink(.right, peak: 0.25), through: &calibrator, time: &time)
        XCTAssertEqual(calibrator.completedWinks, 0)
        XCTAssertEqual(calibrator.lastNote, .tooWeak)
    }

    func testEyeHeldShutIsIgnored() {
        var calibrator: WinkCalibrator = WinkCalibrator()
        var time: TimeInterval = 0
        run(rest(seconds: 1.2), through: &calibrator, time: &time)
        run(wink(.right, peak: 0.9, plateau: 240), through: &calibrator, time: &time)
        XCTAssertEqual(calibrator.completedWinks, 0)
        XCTAssertEqual(calibrator.lastNote, .heldTooLong)
    }

    func testMovingFaceDuringRestStartsTheRestOver() {
        var calibrator: WinkCalibrator = WinkCalibrator()
        var time: TimeInterval = 0
        run(rest(seconds: 0.5), through: &calibrator, time: &time)
        run([BlendShapeReading(eyeBlinkLeft: 0.1, eyeBlinkRight: 0.6)], through: &calibrator, time: &time)
        XCTAssertEqual(calibrator.lastNote, .holdStill)
        XCTAssertEqual(calibrator.phase, .resting)

        run(rest(seconds: 1.2), through: &calibrator, time: &time)
        XCTAssertEqual(calibrator.phase, .winking(WinkCalibrator.Step(eye: .right, number: 1)))
        XCTAssertNil(calibrator.lastNote, "A steady rest clears the note.")
    }
}
