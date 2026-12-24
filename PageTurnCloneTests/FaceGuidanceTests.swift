import AVFoundation
import Combine
import XCTest
@testable import PageTurnClone

/// Every reason a face gesture can fail has a message, and the camera session
/// recovers after an error.
final class FaceGuidanceTests: XCTestCase {

    private func guidance(
        isSupported: Bool = true,
        access: CameraAccess = .allowed,
        problem: TrackingProblem? = nil,
        isFaceLost: Bool = false,
        isTooDark: Bool = false
    ) -> FaceGuidance? {
        FaceGuidance.current(
            isSupported: isSupported,
            access: access,
            problem: problem,
            isFaceLost: isFaceLost,
            isTooDark: isTooDark
        )
    }

    func testNothingShowsWhileGesturesWork() {
        XCTAssertNil(guidance())
        XCTAssertNil(guidance(isTooDark: true), "A dim room is fine while the face is still tracked.")
    }

    func testTheCauseIsShownBeforeTheSymptom() {
        XCTAssertEqual(guidance(isSupported: false, access: .denied, isFaceLost: true), .unsupported)
        XCTAssertEqual(guidance(access: .denied, isFaceLost: true), .cameraOff)
        XCTAssertEqual(guidance(access: .restricted, isFaceLost: true), .cameraRestricted)
        XCTAssertEqual(guidance(problem: .interrupted, isFaceLost: true), .interrupted)
        XCTAssertEqual(guidance(problem: .failed, isFaceLost: true), .failed)
        XCTAssertEqual(guidance(isFaceLost: true, isTooDark: true), .tooDark)
        XCTAssertEqual(guidance(isFaceLost: true), .faceLost)
    }

    func testOnlyLastingProblemsHideWithTheControls() {
        for lasting: FaceGuidance in [.unsupported, .cameraOff, .cameraRestricted] {
            XCTAssertFalse(lasting.staysWhenControlsAreHidden)
        }
        for passing: FaceGuidance in [.interrupted, .failed, .tooDark, .faceLost] {
            XCTAssertTrue(passing.staysWhenControlsAreHidden)
        }
    }

    func testLightNearTheLimitDoesNotFlicker() {
        var monitor: LightMonitor = LightMonitor()
        monitor.update(ambientIntensity: 1000)
        XCTAssertFalse(monitor.isTooDark)
        monitor.update(ambientIntensity: 100)
        XCTAssertTrue(monitor.isTooDark)
        monitor.update(ambientIntensity: 200)
        XCTAssertTrue(monitor.isTooDark, "Between the limits, the last answer holds.")
        monitor.update(ambientIntensity: 300)
        XCTAssertFalse(monitor.isTooDark)
        monitor.update(ambientIntensity: 200)
        XCTAssertFalse(monitor.isTooDark)
    }

    func testAFailedSessionIsReportedAndNotLeftRunning() {
        let tracker: FaceTracker = FaceTracker(settings: .isolated())
        tracker.process(BlendShapeReading(), at: Date())
        tracker.sessionStopped()
        XCTAssertEqual(tracker.problem, .failed)
        XCTAssertFalse(tracker.isRunning, "start() does nothing while this is true.")
        XCTAssertFalse(tracker.faceDetected)
    }

    func testAnInterruptionClearsWhenItEndsButAFailureDoesNot() {
        let tracker: FaceTracker = FaceTracker(settings: .isolated())
        tracker.updateInterrupted(true)
        XCTAssertEqual(tracker.problem, .interrupted)
        tracker.updateInterrupted(false)
        XCTAssertNil(tracker.problem)

        tracker.sessionStopped()
        tracker.updateInterrupted(false)
        XCTAssertEqual(tracker.problem, .failed)
    }

    func testFaceLossIsReportedOnlyAfterItLasts() {
        let isLost: CurrentValueSubject<Bool, Never> = CurrentValueSubject(false)
        var received: [Bool] = []
        let subscription: AnyCancellable = ReaderFaceInput
            .settledLoss(isLost.eraseToAnyPublisher(), delay: 0.2)
            .sink { (value: Bool) in received.append(value) }

        // A glance away, shorter than the delay.
        isLost.send(true)
        isLost.send(false)
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        XCTAssertEqual(received, [false])

        isLost.send(true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        XCTAssertEqual(received, [false, true])

        isLost.send(false)
        XCTAssertEqual(received, [false, true, false], "A face that comes back is reported right away.")
        subscription.cancel()
    }

    func testPermissionIsReadAgainWhenAsked() {
        var access: CameraAccess = .allowed
        let permission: CameraPermission = CameraPermission(currentAccess: { access }, request: {})
        let input: ReaderFaceInput = ReaderFaceInput(
            tracker: FaceTracker(settings: .isolated()),
            permission: permission
        )
        XCTAssertEqual(input.cameraAccess, .allowed)
        access = .denied
        input.refreshCameraAccess()
        XCTAssertEqual(input.cameraAccess, .denied)
    }

    func testPermissionStatusesAreTranslated() {
        XCTAssertEqual(CameraPermission.access(from: .notDetermined), .notAsked)
        XCTAssertEqual(CameraPermission.access(from: .authorized), .allowed)
        XCTAssertEqual(CameraPermission.access(from: .denied), .denied)
        XCTAssertEqual(CameraPermission.access(from: .restricted), .restricted)
    }

#if targetEnvironment(simulator)
    func testTheSimulatorSaysItIsUnsupported() {
        let input: ReaderFaceInput = ReaderFaceInput(tracker: FaceTracker(settings: .isolated()))
        XCTAssertEqual(input.guidance, .unsupported)
    }
#endif
}
