import Combine
import Foundation

/// What the reader needs from face tracking, and nothing more.
///
/// FaceTracker publishes new numbers about 60 times a second. Watching it
/// directly would redraw the sheet music at that rate, so this republishes
/// only the things that change rarely.
final class ReaderFaceInput: ObservableObject {

    @Published private(set) var isFaceLost: Bool = true
    @Published private(set) var turnCue: PageTurnGesture?

    let tracker: FaceTracker
    private var cueRemoval: DispatchWorkItem?

    init(tracker: FaceTracker = FaceTracker()) {
        self.tracker = tracker
        tracker.$faceDetected
            .map { (isDetected: Bool) -> Bool in !isDetected }
            .removeDuplicates()
            .assign(to: &$isFaceLost)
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

    /// Show a brief confirmation of a page turn.
    func showCue(for gesture: PageTurnGesture) {
        cueRemoval?.cancel()
        turnCue = gesture
        let removal: DispatchWorkItem = DispatchWorkItem { [weak self] in
            self?.turnCue = nil
        }
        cueRemoval = removal
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: removal)
    }
}
