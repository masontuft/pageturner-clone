import ARKit
import Foundation

/// Runs the ARKit face tracking session and publishes blend shape readings.
/// This is the only type that knows about ARKit. Everything downstream,
/// the recognizer and the UI, works with plain numbers.
///
/// All session callbacks are handled on the main queue, so the recognizer
/// is only ever touched from one thread.
final class FaceTracker: NSObject, ObservableObject, ARSessionDelegate {

    @Published private(set) var isSupported = ARFaceTrackingConfiguration.isSupported
    @Published private(set) var faceDetected = false
    @Published private(set) var reading = BlendShapeReading()
    @Published private(set) var baselines: [String: Float] = [:]
    @Published private(set) var lastGesture: PageTurnGesture?
    @Published private(set) var lastGestureAt: Date?

    @Published var gestureMode: GestureMode = .both {
        didSet { recognizer.mode = gestureMode }
    }

    private let session = ARSession()
    private var recognizer = GestureRecognizer()
    private var isRunning = false

    override init() {
        super.init()
        session.delegate = self
    }

    /// Start the TrueDepth session. Does nothing on devices without a
    /// TrueDepth camera, or if the session is already running.
    func start() {
        guard isSupported, !isRunning else { return }
        let configuration = ARFaceTrackingConfiguration()
        configuration.maximumNumberOfTrackedFaces = 1
        session.run(configuration)
        isRunning = true
    }

    /// Pause the session and clear the face state. Call when the view
    /// disappears or the app backgrounds, so the camera is not left running.
    func stop() {
        guard isRunning else { return }
        session.pause()
        isRunning = false
        recognizer.reset()
        faceDetected = false
    }

    /// Forget the resting baselines so they re-learn from the current face.
    func resetBaselines() {
        recognizer.reset()
        baselines = [:]
    }

    // MARK: - ARSessionDelegate

    func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        handle(anchors: anchors)
    }

    func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        handle(anchors: anchors)
    }

    func session(_ session: ARSession, didRemove anchors: [ARAnchor]) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if anchors.contains(where: { $0 is ARFaceAnchor }) {
                self.updateFaceDetected(false)
            }
        }
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        DispatchQueue.main.async { [weak self] in
            self?.updateFaceDetected(false)
        }
    }

    func sessionWasInterrupted(_ session: ARSession) {
        DispatchQueue.main.async { [weak self] in
            self?.updateFaceDetected(false)
        }
    }

    func sessionInterruptionEnded(_ session: ARSession) {
        // The session resumes on its own. Nothing to do here.
    }

    private func handle(anchors: [ARAnchor]) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            guard let faceAnchor = anchors.compactMap({ $0 as? ARFaceAnchor }).first else {
                self.updateFaceDetected(false)
                return
            }
            let shapes = faceAnchor.blendShapes
            let reading = BlendShapeReading(
                jawOpen: shapes[.jawOpen]?.floatValue ?? 0,
                mouthLeft: shapes[.mouthLeft]?.floatValue ?? 0,
                mouthRight: shapes[.mouthRight]?.floatValue ?? 0,
                mouthSmileLeft: shapes[.mouthSmileLeft]?.floatValue ?? 0,
                mouthSmileRight: shapes[.mouthSmileRight]?.floatValue ?? 0,
                eyeBlinkLeft: shapes[.eyeBlinkLeft]?.floatValue ?? 0,
                eyeBlinkRight: shapes[.eyeBlinkRight]?.floatValue ?? 0,
                mouthPucker: shapes[.mouthPucker]?.floatValue ?? 0,
                cheekPuff: shapes[.cheekPuff]?.floatValue ?? 0,
                tongueOut: shapes[.tongueOut]?.floatValue ?? 0
            )
            let event = self.recognizer.update(with: reading, at: Date())
            self.faceDetected = true
            self.reading = reading
            self.baselines = self.recognizer.displayedBaselines
            if let event {
                self.lastGesture = event
                self.lastGestureAt = Date()
            }
        }
    }

    private func updateFaceDetected(_ detected: Bool) {
        if faceDetected != detected {
            faceDetected = detected
        }
        if !detected {
            recognizer.reset()
        }
    }
}
