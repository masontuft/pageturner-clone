import Combine
import XCTest
@testable import PageTurnClone

/// The calibration model between the camera and the sliders. Frames go in
/// through the tracker's own process method, the same door ARKit uses.
final class WinkCalibrationModelTests: XCTestCase {

    private let frameLength: TimeInterval = 1.0 / 60.0

    /// A rest and then six winks of the given peak and plateau, at 60 frames
    /// per second, as scripted frames.
    private func frames(peak: Float, plateau: Int, winks: Int = 6) -> [SimulatedFrame] {
        let resting: Float = 0.1
        var readings: [BlendShapeReading] = Array(
            repeating: BlendShapeReading(eyeBlinkLeft: resting, eyeBlinkRight: resting),
            count: 72
        )
        for index: Int in 0..<winks {
            let isRight: Bool = index < 3
            var values: [Float] = [0.25, 0.5, 0.75].map { resting + (peak - resting) * $0 }
            values.append(contentsOf: Array(repeating: peak, count: plateau))
            values.append(contentsOf: [0.75, 0.5, 0.25].map { resting + (peak - resting) * $0 })
            for value in values {
                readings.append(isRight
                    ? BlendShapeReading(eyeBlinkLeft: resting, eyeBlinkRight: value)
                    : BlendShapeReading(eyeBlinkLeft: value, eyeBlinkRight: resting))
            }
            readings.append(contentsOf: Array(
                repeating: BlendShapeReading(eyeBlinkLeft: resting, eyeBlinkRight: resting),
                count: 18
            ))
        }
        return readings.enumerated().map { SimulatedFrame(offset: TimeInterval($0.offset) * frameLength, reading: $0.element) }
    }

    private func feed(_ frames: [SimulatedFrame], to tracker: FaceTracker) {
        for frame in frames {
            tracker.process(frame.reading, at: Date(timeIntervalSinceReferenceDate: frame.offset))
        }
    }

    func testSimulatedCalibrationFinishesWithAResult() throws {
        let tracker: FaceTracker = FaceTracker(settings: .isolated())
        let model: WinkCalibrationModel = WinkCalibrationModel(tracker: tracker)
        feed(SimulatedCalibration.frames, to: tracker)

        XCTAssertEqual(model.snapshot.phase, .finished)
        XCTAssertEqual(model.snapshot.completedWinks, 6)
        let result: WinkCalibrator.Result = try XCTUnwrap(model.snapshot.result)
        XCTAssertTrue(result.didFit)
    }

    func testSlidersChangeOnlyWhenTheResultIsApplied() throws {
        let settings: GestureSettings = .isolated()
        let tracker: FaceTracker = FaceTracker(settings: settings)
        let model: WinkCalibrationModel = WinkCalibrationModel(tracker: tracker)
        // Light, short winks, so the result is well away from standard.
        feed(frames(peak: 0.4, plateau: 6), to: tracker)
        let result: WinkCalibrator.Result = try XCTUnwrap(model.snapshot.result)
        XCTAssertNotEqual(result.sensitivity, GestureSensitivity.standard)

        XCTAssertEqual(tracker.gestureSensitivity, GestureSensitivity.standard, "Nothing changes before Use These Settings.")
        XCTAssertEqual(tracker.gestureDurationSensitivity, GestureSensitivity.standard)

        model.apply()
        XCTAssertEqual(tracker.gestureSensitivity, result.sensitivity)
        XCTAssertEqual(tracker.gestureDurationSensitivity, result.durationSensitivity)

        let relaunched: FaceTracker = FaceTracker(settings: settings)
        XCTAssertEqual(relaunched.gestureSensitivity, result.sensitivity, "The applied sliders are saved.")
        XCTAssertEqual(relaunched.gestureDurationSensitivity, result.durationSensitivity)
    }

    func testApplyDoesNothingBeforeTheResultExists() {
        let tracker: FaceTracker = FaceTracker(settings: .isolated())
        let model: WinkCalibrationModel = WinkCalibrationModel(tracker: tracker)
        model.apply()
        XCTAssertEqual(tracker.gestureSensitivity, GestureSensitivity.standard)
        XCTAssertEqual(tracker.gestureDurationSensitivity, GestureSensitivity.standard)
    }

    func testAppliedSlidersMakeTheLightWinkTurnAPage() throws {
        let tracker: FaceTracker = FaceTracker(settings: .isolated())
        let model: WinkCalibrationModel = WinkCalibrationModel(tracker: tracker)
        let light: [SimulatedFrame] = frames(peak: 0.4, plateau: 6)
        feed(light, to: tracker)
        // At standard these winks never turned a page.
        XCTAssertNil(tracker.lastGesture)

        model.apply()
        tracker.resetBaselines()
        // A fresh run of the same wink, now with the calibrated sliders.
        let later: TimeInterval = 100
        for frame in frames(peak: 0.4, plateau: 6, winks: 1) {
            tracker.process(frame.reading, at: Date(timeIntervalSinceReferenceDate: later + frame.offset))
        }
        XCTAssertEqual(tracker.lastGesture, .nextPage)
    }

    func testLosingTheFaceRestartsAnUnfinishedCalibration() {
        let tracker: FaceTracker = FaceTracker(settings: .isolated())
        let model: WinkCalibrationModel = WinkCalibrationModel(tracker: tracker)
        feed(Array(frames(peak: 0.9, plateau: 18, winks: 2).prefix(72 + 2 * 42)), to: tracker)
        XCTAssertEqual(model.snapshot.completedWinks, 2)

        tracker.updateFaceDetected(false)
        XCTAssertEqual(model.snapshot.phase, .resting)
        XCTAssertEqual(model.snapshot.completedWinks, 0)
        XCTAssertFalse(model.snapshot.isFaceVisible)
    }

    func testAFinishedResultSurvivesLosingTheFace() {
        let tracker: FaceTracker = FaceTracker(settings: .isolated())
        let model: WinkCalibrationModel = WinkCalibrationModel(tracker: tracker)
        feed(SimulatedCalibration.frames, to: tracker)
        tracker.updateFaceDetected(false)
        XCTAssertEqual(model.snapshot.phase, .finished)
        XCTAssertNotNil(model.snapshot.result)
    }

    func testRestartClearsTheResult() {
        let tracker: FaceTracker = FaceTracker(settings: .isolated())
        let model: WinkCalibrationModel = WinkCalibrationModel(tracker: tracker)
        feed(SimulatedCalibration.frames, to: tracker)
        model.restart()
        XCTAssertEqual(model.snapshot.phase, .resting)
        XCTAssertNil(model.snapshot.result)
        XCTAssertEqual(model.snapshot.completedWinks, 0)
    }

    func testTheScreenIsToldAboutChangesNotAboutEveryFrame() {
        let tracker: FaceTracker = FaceTracker(settings: .isolated())
        let model: WinkCalibrationModel = WinkCalibrationModel(tracker: tracker)
        var updateCount: Int = 0
        let subscription: AnyCancellable = model.$snapshot.dropFirst().sink { (_: WinkCalibrationSnapshot) in
            updateCount += 1
        }
        let script: [SimulatedFrame] = SimulatedCalibration.frames
        feed(script, to: tracker)
        subscription.cancel()

        XCTAssertGreaterThan(script.count, 300)
        XCTAssertLessThan(updateCount, 20, "Redrawing at the camera rate would be hundreds of updates, not \(updateCount).")
    }
}
