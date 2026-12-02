import Combine
import Foundation

/// What the calibration screen shows, copied out of the calibrator. The screen
/// redraws only when one of these changes, not at every camera frame.
struct WinkCalibrationSnapshot: Equatable {
    var phase: WinkCalibrator.Phase
    var completedWinks: Int
    var totalWinks: Int
    var note: WinkCalibrator.Note?
    var result: WinkCalibrator.Result?
    var isFaceVisible: Bool
}

/// Connects the calibrator to the camera. It listens to the tracker's frames,
/// feeds the calibrator, and only on the person's say-so writes the result to
/// the two sliders.
final class WinkCalibrationModel: ObservableObject {

    @Published private(set) var snapshot: WinkCalibrationSnapshot

    private var calibrator: WinkCalibrator
    private var isFaceVisible: Bool
    private let tracker: FaceTracker
    private var subscriptions: Set<AnyCancellable> = []

    init(tracker: FaceTracker, winksPerEye: Int = 3) {
        self.tracker = tracker
        let calibrator: WinkCalibrator = WinkCalibrator(winksPerEye: winksPerEye)
        self.calibrator = calibrator
        self.isFaceVisible = tracker.faceDetected
        self.snapshot = WinkCalibrationSnapshot(
            phase: calibrator.phase,
            completedWinks: 0,
            totalWinks: calibrator.totalWinks,
            note: nil,
            result: nil,
            isFaceVisible: tracker.faceDetected
        )

        tracker.frames
            .sink { [weak self] (frame: FaceFrame) in
                self?.receive(frame)
            }
            .store(in: &subscriptions)

        tracker.$faceDetected
            .removeDuplicates()
            .sink { [weak self] (isDetected: Bool) in
                self?.faceChanged(isDetected)
            }
            .store(in: &subscriptions)
    }

    /// Throw away what was recorded and start from the rest again.
    func restart() {
        calibrator.restart()
        publish()
    }

    /// Give the result to the tracker's two sliders, which also saves it.
    func apply() {
        guard let result: WinkCalibrator.Result = snapshot.result else { return }
        tracker.gestureSensitivity = result.sensitivity
        tracker.gestureDurationSensitivity = result.durationSensitivity
    }

    private func receive(_ frame: FaceFrame) {
        calibrator.add(frame.reading, at: frame.time)
        publish()
    }

    /// A lost face leaves a gap in the rest or a wink, so start over. A
    /// finished result is kept, so looking away to read it does not erase it.
    private func faceChanged(_ isDetected: Bool) {
        isFaceVisible = isDetected
        if !isDetected && calibrator.phase != .finished {
            calibrator.restart()
        }
        publish()
    }

    private func publish() {
        let latest: WinkCalibrationSnapshot = WinkCalibrationSnapshot(
            phase: calibrator.phase,
            completedWinks: calibrator.completedWinks,
            totalWinks: calibrator.totalWinks,
            note: calibrator.lastNote,
            result: calibrator.result,
            isFaceVisible: isFaceVisible
        )
        if latest != snapshot {
            snapshot = latest
        }
    }
}
