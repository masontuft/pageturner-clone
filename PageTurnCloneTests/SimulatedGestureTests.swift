import XCTest
@testable import PageTurnClone

/// Checks that each simulator button's script does what its label says when
/// it goes through the same processing path as a camera frame.
final class SimulatedGestureTests: XCTestCase {

    private func detectedGesture(for gesture: SimulatedGesture) -> PageTurnGesture? {
        let tracker: FaceTracker = FaceTracker(settings: .isolated())
        tracker.gestureMode = .both
        let start: Date = Date(timeIntervalSinceReferenceDate: 0)
        for frame in gesture.frames {
            tracker.process(frame.reading, at: start.addingTimeInterval(frame.offset))
        }
        return tracker.lastGesture
    }

    func testBlinkIsIgnored() {
        XCTAssertNil(detectedGesture(for: .blink))
    }

    func testRightGesturesTurnToNextPage() {
        XCTAssertEqual(detectedGesture(for: .winkRight), .nextPage)
        XCTAssertEqual(detectedGesture(for: .mouthRight), .nextPage)
    }

    func testLeftGesturesTurnToPreviousPage() {
        XCTAssertEqual(detectedGesture(for: .winkLeft), .previousPage)
        XCTAssertEqual(detectedGesture(for: .mouthLeft), .previousPage)
    }
}
