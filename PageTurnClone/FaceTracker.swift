import ARKit
import Combine
import Foundation

/// One reading with the time it was taken, for anything that needs the frames
/// themselves, such as the wink calibration.
struct FaceFrame {
    let reading: BlendShapeReading
    let time: Date
}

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
    @Published private(set) var isSimulating = false
    @Published private(set) var winkPeaks = WinkPeaks()
    @Published private(set) var isRunning: Bool = false
    /// Set when the camera session itself stopped, not just the face.
    @Published private(set) var problem: TrackingProblem?
    @Published private(set) var isTooDark: Bool = false

    @Published var gestureMode: GestureMode {
        didSet {
            recognizer.mode = gestureMode
            settings.mode = gestureMode
        }
    }

    @Published var isWinkSwapped: Bool {
        didSet {
            recognizer.isWinkSwapped = isWinkSwapped
            settings.isWinkSwapped = isWinkSwapped
        }
    }

    /// 0 to 1, where 0.5 is standard. Higher accepts smaller gestures.
    @Published var gestureSensitivity: Float {
        didSet {
            recognizer.sensitivity = gestureSensitivity
            settings.sensitivity = gestureSensitivity
        }
    }

    /// 0 to 1, where 0.5 is standard. Higher accepts shorter gestures.
    @Published var gestureDurationSensitivity: Float {
        didSet {
            recognizer.durationSensitivity = gestureDurationSensitivity
            settings.durationSensitivity = gestureDurationSensitivity
        }
    }

    private let settings: GestureSettings

    /// One value per detected gesture, for whoever turns the pages.
    let gestures = PassthroughSubject<PageTurnGesture, Never>()

    /// Every frame, about 60 a second. Nothing observes this by default, so it
    /// costs nothing until the calibration screen subscribes.
    let frames = PassthroughSubject<FaceFrame, Never>()

    private let session = ARSession()
    private var recognizer = GestureRecognizer()
    private var lightMonitor: LightMonitor = LightMonitor()

    init(settings: GestureSettings = GestureSettings()) {
        self.settings = settings
        gestureMode = settings.mode
        isWinkSwapped = settings.isWinkSwapped
        gestureSensitivity = settings.sensitivity
        gestureDurationSensitivity = settings.durationSensitivity
        super.init()
        recognizer.mode = gestureMode
        recognizer.isWinkSwapped = isWinkSwapped
        recognizer.sensitivity = gestureSensitivity
        recognizer.durationSensitivity = gestureDurationSensitivity
        session.delegate = self
    }

    /// Start the face tracking session. Does nothing on unsupported
    /// devices, or if the session is already running. After a failure this
    /// starts it again.
    func start() {
        guard isSupported, !isRunning else { return }
        let configuration = ARFaceTrackingConfiguration()
        configuration.maximumNumberOfTrackedFaces = 1
        problem = nil
        lightMonitor = LightMonitor()
        isTooDark = false
        session.run(configuration)
        isRunning = true
    }

    /// Pause the session and clear the face state. Call when the view
    /// disappears or the app backgrounds, so the camera is not left running.
    func stop() {
        guard isRunning else { return }
        session.pause()
        isRunning = false
        problem = nil
        recognizer.reset()
        faceDetected = false
    }

    /// Forget the resting baselines so they re-learn from the current face.
    func resetBaselines() {
        recognizer.reset()
        baselines = [:]
    }

    /// Run one frame through the recognizer and publish the result. ARKit
    /// frames and simulated frames both come through here.
    func process(_ reading: BlendShapeReading, at time: Date) {
        let event: PageTurnGesture? = recognizer.update(with: reading, at: time)
        faceDetected = true
        self.reading = reading
        winkPeaks.record(reading)
        baselines = recognizer.displayedBaselines
        if let detectedGesture = event {
            lastGesture = detectedGesture
            lastGestureAt = Date()
            gestures.send(detectedGesture)
        }
        frames.send(FaceFrame(reading: reading, time: time))
    }

#if targetEnvironment(simulator)
    /// Play a scripted gesture in real time, so the values move on screen.
    /// The recognizer is given the script's own timestamps, so a late wake
    /// from sleep cannot change how long the gesture appears to be held.
    @MainActor
    func play(_ gesture: SimulatedGesture) async {
        await play(frames: gesture.frames)
    }

    /// Play any scripted frames the same way, for example a whole calibration.
    @MainActor
    func play(frames: [SimulatedFrame]) async {
        guard !isSimulating else { return }
        isSimulating = true
        lastGesture = nil
        lastGestureAt = nil
        let start: Date = Date()
        for frame in frames {
            process(frame.reading, at: start.addingTimeInterval(frame.offset))
            try? await Task.sleep(for: .seconds(1.0 / 60.0))
        }
        faceDetected = false
        isSimulating = false
    }
#endif

    /// Start the wink peaks over, before trying another wink.
    func resetWinkPeaks() {
        winkPeaks = WinkPeaks()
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

    /// Only the light level is read. The frame, and the camera image in it,
    /// is never kept.
    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard let intensity = frame.lightEstimate?.ambientIntensity else { return }
        DispatchQueue.main.async { [weak self] in
            self?.updateLight(ambientIntensity: Double(intensity))
        }
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        DispatchQueue.main.async { [weak self] in
            self?.sessionStopped()
        }
    }

    func sessionWasInterrupted(_ session: ARSession) {
        DispatchQueue.main.async { [weak self] in
            self?.updateInterrupted(true)
        }
    }

    func sessionInterruptionEnded(_ session: ARSession) {
        // The session resumes on its own, so only the message has to go.
        DispatchQueue.main.async { [weak self] in
            self?.updateInterrupted(false)
        }
    }

    /// The session ended with an error. ARKit does not restart it, so mark it
    /// as not running, which lets start() run it again.
    func sessionStopped() {
        isRunning = false
        problem = .failed
        updateFaceDetected(false)
    }

    func updateInterrupted(_ isInterrupted: Bool) {
        if isInterrupted {
            problem = .interrupted
            updateFaceDetected(false)
        } else if problem == .interrupted {
            problem = nil
        }
    }

    /// Publishes only when the answer changes, not 60 times a second.
    func updateLight(ambientIntensity: Double) {
        lightMonitor.update(ambientIntensity: ambientIntensity)
        if isTooDark != lightMonitor.isTooDark {
            isTooDark = lightMonitor.isTooDark
        }
    }

    /// Translate ARKit's values into a reading where left and right mean the
    /// user's own left and right. On a real device ARKit's sides came out
    /// mirrored for both mouth and eyes, so every left and right pair is
    /// swapped here.
    static func reading(from shapes: [ARFaceAnchor.BlendShapeLocation: NSNumber]) -> BlendShapeReading {
        BlendShapeReading(
            jawOpen: shapes[.jawOpen]?.floatValue ?? 0,
            mouthLeft: shapes[.mouthRight]?.floatValue ?? 0,
            mouthRight: shapes[.mouthLeft]?.floatValue ?? 0,
            mouthSmileLeft: shapes[.mouthSmileRight]?.floatValue ?? 0,
            mouthSmileRight: shapes[.mouthSmileLeft]?.floatValue ?? 0,
            eyeBlinkLeft: shapes[.eyeBlinkRight]?.floatValue ?? 0,
            eyeBlinkRight: shapes[.eyeBlinkLeft]?.floatValue ?? 0,
            mouthPucker: shapes[.mouthPucker]?.floatValue ?? 0,
            cheekPuff: shapes[.cheekPuff]?.floatValue ?? 0,
            tongueOut: shapes[.tongueOut]?.floatValue ?? 0
        )
    }

    private func handle(anchors: [ARAnchor]) {
        DispatchQueue.main.async { [weak self] in
            // A frame already on its way when the session stopped is ignored.
            guard let self, self.isRunning else { return }
            // ARKit can keep sending an anchor for a face it has lost, with
            // isTracked set to false.
            guard let faceAnchor = anchors.compactMap({ $0 as? ARFaceAnchor }).first,
                  faceAnchor.isTracked else {
                self.updateFaceDetected(false)
                return
            }
            let reading: BlendShapeReading = Self.reading(from: faceAnchor.blendShapes)
            self.process(reading, at: Date())
        }
    }

    func updateFaceDetected(_ detected: Bool) {
        if faceDetected != detected {
            faceDetected = detected
        }
        if !detected {
            recognizer.reset()
        }
    }
}
