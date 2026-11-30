import Combine
import XCTest
@testable import PageTurnClone

/// The shared cooldown, and how gestures and face loss reach the reader.
final class ReaderControlTests: XCTestCase {

    private func feed(
        _ recognizer: inout GestureRecognizer,
        reading: BlendShapeReading,
        from startFrame: Int,
        frames: Int
    ) -> [PageTurnGesture] {
        var events: [PageTurnGesture] = []
        for frame in startFrame..<(startFrame + frames) {
            let time: Date = Date(timeIntervalSinceReferenceDate: TimeInterval(frame) / 60.0)
            if let event = recognizer.update(with: reading, at: time) {
                events.append(event)
            }
        }
        return events
    }

    func testADifferentGestureInsideTheCooldownDoesNotTurnAgain() {
        var recognizer: GestureRecognizer = GestureRecognizer()
        let rest: BlendShapeReading = BlendShapeReading()
        var events: [PageTurnGesture] = feed(&recognizer, reading: rest, from: 0, frames: 30)
        events += feed(&recognizer, reading: BlendShapeReading(eyeBlinkRight: 0.9), from: 30, frames: 15)
        // A mouth shift right after the wink, well inside 0.8 s, then released.
        events += feed(&recognizer, reading: BlendShapeReading(mouthRight: 0.8), from: 45, frames: 15)
        events += feed(&recognizer, reading: rest, from: 60, frames: 60)
        XCTAssertEqual(events, [.nextPage])

        // Once the cooldown has passed, the other gesture works.
        events = feed(&recognizer, reading: BlendShapeReading(mouthLeft: 0.8), from: 120, frames: 15)
        XCTAssertEqual(events, [.previousPage])
    }

    func testTrackerSendsOneEventPerGesture() {
        let tracker: FaceTracker = FaceTracker(settings: .isolated())
        var received: [PageTurnGesture] = []
        let subscription: AnyCancellable = tracker.gestures.sink { received.append($0) }
        for frame in SimulatedGesture.winkRight.frames {
            tracker.process(frame.reading, at: Date(timeIntervalSinceReferenceDate: frame.offset))
        }
        XCTAssertEqual(received, [.nextPage])
        subscription.cancel()
    }

    func testWinkIsTheDefaultSoAMouthShiftIsIgnored() {
        let tracker: FaceTracker = FaceTracker(settings: .isolated())
        for frame in SimulatedGesture.mouthRight.frames {
            tracker.process(frame.reading, at: Date(timeIntervalSinceReferenceDate: frame.offset))
        }
        XCTAssertNil(tracker.lastGesture)
    }

    func testFaceIsLostUntilAFrameArrives() {
        let input: ReaderFaceInput = ReaderFaceInput(tracker: FaceTracker(settings: .isolated()))
        XCTAssertTrue(input.isFaceLost)
        input.tracker.process(BlendShapeReading(), at: Date())
        XCTAssertFalse(input.isFaceLost)
    }

    func testCameraRunsOnlyWithADocumentOrTheTestScreen() {
        XCTAssertFalse(ReaderFaceInput.shouldRunCamera(hasDocument: false, isTestingFace: false, isInBackground: false))
        XCTAssertTrue(ReaderFaceInput.shouldRunCamera(hasDocument: true, isTestingFace: false, isInBackground: false))
        XCTAssertTrue(ReaderFaceInput.shouldRunCamera(hasDocument: false, isTestingFace: true, isInBackground: false))
        XCTAssertFalse(ReaderFaceInput.shouldRunCamera(hasDocument: true, isTestingFace: true, isInBackground: true))
    }
}
