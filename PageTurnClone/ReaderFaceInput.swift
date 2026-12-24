import Combine
import Foundation

/// What the reader needs from face tracking, and nothing more.
///
/// FaceTracker publishes new numbers about 60 times a second. Watching it
/// directly would redraw the sheet music at that rate, so this republishes
/// only the things that change rarely.
final class ReaderFaceInput: ObservableObject {

    /// How long a face must be gone before the reader says so, so that a
    /// glance away or the camera starting up does not flash a message.
    static let faceLossDelay: TimeInterval = 1.5

    @Published private(set) var isFaceLost: Bool = true
    @Published private(set) var guidance: FaceGuidance?
    @Published private(set) var cameraAccess: CameraAccess
    @Published private(set) var turnCue: TurnCue?

    let tracker: FaceTracker
    private let permission: CameraPermission
    private var isRequestingCamera: Bool = false
    private var cueRemoval: DispatchWorkItem?

    init(tracker: FaceTracker = FaceTracker(), permission: CameraPermission = .live) {
        self.tracker = tracker
        self.permission = permission
        cameraAccess = permission.currentAccess()

        tracker.$faceDetected
            .map { (isDetected: Bool) -> Bool in !isDetected }
            .removeDuplicates()
            .assign(to: &$isFaceLost)

        // A face can only be lost while the camera is looking for one.
        let isLostWhileRunning: AnyPublisher<Bool, Never> = tracker.$faceDetected
            .combineLatest(tracker.$isRunning)
            .map { (isDetected: Bool, isRunning: Bool) -> Bool in isRunning && !isDetected }
            .eraseToAnyPublisher()
        let isSupported: Bool = tracker.isSupported

        $cameraAccess
            .combineLatest(
                tracker.$problem,
                Self.settledLoss(isLostWhileRunning, delay: Self.faceLossDelay),
                tracker.$isTooDark
            )
            .map { (access: CameraAccess, problem: TrackingProblem?, isLost: Bool, isTooDark: Bool) -> FaceGuidance? in
                FaceGuidance.current(
                    isSupported: isSupported,
                    access: access,
                    problem: problem,
                    isFaceLost: isLost,
                    isTooDark: isTooDark
                )
            }
            .removeDuplicates()
            .assign(to: &$guidance)
    }

    /// Passes "lost" on only after it has lasted for `delay`, and "found"
    /// right away.
    static func settledLoss(_ isLost: AnyPublisher<Bool, Never>, delay: TimeInterval) -> AnyPublisher<Bool, Never> {
        isLost
            .removeDuplicates()
            .map { (isLostNow: Bool) -> AnyPublisher<Bool, Never> in
                guard isLostNow else {
                    return Just(false).eraseToAnyPublisher()
                }
                return Just(true)
                    .delay(for: .seconds(delay), scheduler: DispatchQueue.main)
                    .eraseToAnyPublisher()
            }
            .switchToLatest()
            .prepend(false)
            .removeDuplicates()
            .eraseToAnyPublisher()
    }

    /// The camera runs only while there is something for it to do.
    static func shouldRunCamera(hasDocument: Bool, isTestingFace: Bool, isInBackground: Bool) -> Bool {
        !isInBackground && (hasDocument || isTestingFace)
    }

    func setCameraRunning(_ isRunning: Bool) {
        if isRunning {
            tracker.start()
        } else {
            tracker.stop()
        }
    }

    /// Read the current permission again. It can change while the app is away.
    func refreshCameraAccess() {
        let latest: CameraAccess = permission.currentAccess()
        if latest != cameraAccess {
            cameraAccess = latest
        }
    }

    /// Show the system camera prompt, but only if it has never been answered
    /// and this device could use the camera.
    @MainActor
    func requestCameraIfNeeded() async {
        guard tracker.isSupported, cameraAccess == .notAsked, !isRequestingCamera else { return }
        isRequestingCamera = true
        await permission.request()
        isRequestingCamera = false
        refreshCameraAccess()
    }

    /// Show a brief confirmation of a page turn.
    func showCue(_ cue: TurnCue) {
        cueRemoval?.cancel()
        turnCue = cue
        let removal: DispatchWorkItem = DispatchWorkItem { [weak self] in
            self?.turnCue = nil
        }
        cueRemoval = removal
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: removal)
    }
}
