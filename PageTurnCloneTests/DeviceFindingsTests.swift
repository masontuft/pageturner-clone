import ARKit
import XCTest
@testable import PageTurnClone

/// Covers what the first real device run turned up: mouth direction and the
/// wink peak readout.
final class DeviceFindingsTests: XCTestCase {

    func testMouthSidesAreSwappedToTheUsersView() {
        let reading: BlendShapeReading = FaceTracker.reading(from: [.mouthLeft: 0.8, .mouthRight: 0.1])
        XCTAssertEqual(reading.mouthRight, 0.8)
        XCTAssertEqual(reading.mouthLeft, 0.1)
    }

    func testEyeSidesAreSwappedToTheUsersView() {
        let reading: BlendShapeReading = FaceTracker.reading(from: [.eyeBlinkLeft: 0.8, .eyeBlinkRight: 0.1])
        XCTAssertEqual(reading.eyeBlinkRight, 0.8)
        XCTAssertEqual(reading.eyeBlinkLeft, 0.1)
    }

    /// The peak values from Mason's iPad. A held wink of this size must fire.
    func testMeasuredWinksTurnThePage() {
        XCTAssertEqual(gesture(holdingLeftEye: 0.19, rightEye: 0.90), .nextPage)
        XCTAssertEqual(gesture(holdingLeftEye: 0.94, rightEye: 0.24), .previousPage)
    }

    private func gesture(holdingLeftEye: Float, rightEye: Float) -> PageTurnGesture? {
        var recognizer: GestureRecognizer = GestureRecognizer()
        let start: Date = Date(timeIntervalSinceReferenceDate: 0)
        var detected: PageTurnGesture? = nil
        for index in 0..<60 {
            let isHolding: Bool = index >= 30
            let reading: BlendShapeReading = BlendShapeReading(
                eyeBlinkLeft: isHolding ? holdingLeftEye : 0.1,
                eyeBlinkRight: isHolding ? rightEye : 0.1
            )
            if let event = recognizer.update(with: reading, at: start.addingTimeInterval(TimeInterval(index) / 60.0)) {
                detected = event
            }
        }
        return detected
    }

    func testPeaksKeepTheHighestValuesAfterTheFaceRelaxes() {
        var peaks: WinkPeaks = WinkPeaks()
        peaks.record(BlendShapeReading(eyeBlinkLeft: 0.25, eyeBlinkRight: 0.75))
        peaks.record(BlendShapeReading(eyeBlinkLeft: 0.125, eyeBlinkRight: 0.125))
        XCTAssertEqual(peaks.eyeBlinkLeft, 0.25)
        XCTAssertEqual(peaks.eyeBlinkRight, 0.75)
        XCTAssertEqual(peaks.rightWinkGap, 0.5)
        XCTAssertEqual(peaks.leftWinkGap, 0)
    }

    func testEvenBlinkLeavesNoWinkGap() {
        var peaks: WinkPeaks = WinkPeaks()
        peaks.record(BlendShapeReading(eyeBlinkLeft: 0.8, eyeBlinkRight: 0.8))
        XCTAssertEqual(peaks.leftWinkGap, 0)
        XCTAssertEqual(peaks.rightWinkGap, 0)
    }
}
