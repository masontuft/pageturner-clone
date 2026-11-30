import Foundation

/// A page turn event the recognizer can emit.
enum PageTurnGesture: Equatable {
    case nextPage
    case previousPage
}

/// Which gestures the recognizer listens for.
enum GestureMode: String, CaseIterable {
    case mouth
    case wink
    case both
}

/// Pure gesture logic. Takes blend shape numbers in, emits page turn events
/// out. No ARKit dependency, so it runs in unit tests with scripted number
/// sequences and no camera.
///
/// The design follows the guide: measure each value against a resting
/// baseline that adapts slowly, never against zero. A plain blink is
/// ignored because both eyes move together; a wink counts because one eye
/// closes much more than the other. A gesture must be held briefly, then
/// the recognizer waits out a cooldown and requires the face to return to
/// rest before it can fire again, so one wink turns one page, not two.
struct GestureRecognizer {

    struct Configuration {
        /// How far a value must rise above its own resting baseline.
        var winkThresholdAboveBaseline: Float = 0.35
        /// How much more one eye must close than the other for a wink.
        var winkAsymmetryThreshold: Float = 0.25
        /// How far a mouth shift must rise above its own resting baseline.
        var mouthThresholdAboveBaseline: Float = 0.35
        /// How much more one side must move than the other for a mouth shift.
        var mouthAsymmetryThreshold: Float = 0.2
        /// How long the gesture must be held before it fires.
        var holdDuration: TimeInterval = 0.15
        /// How long after a fire before another gesture can fire.
        var cooldown: TimeInterval = 0.8
        /// Time constant for the resting baseline tracker, about 3 seconds.
        var baselineTimeConstant: TimeInterval = 3.0
        /// A value within this far of its baseline counts as at rest.
        var restBand: Float = 0.05
    }

    var configuration = Configuration()
    var mode: GestureMode = .both
    /// When true, a left wink goes forward and a right wink goes back.
    var isWinkSwapped: Bool = false

    /// The current resting baseline for each tracked value, for the debug view.
    var displayedBaselines: [String: Float] {
        [
            "Eye Blink Left": winkLeft.baseline,
            "Eye Blink Right": winkRight.baseline,
            "Mouth Left": mouthLeft.baseline,
            "Mouth Right": mouthRight.baseline,
        ]
    }

    private struct Channel {
        var baseline: Float = 0
        var candidateStart: Date?
        var armed: Bool = true

        /// Move the baseline toward the current value, but only while the value
        /// looks at rest. A held gesture never becomes the new normal.
        mutating func adaptBaseline(value: Float, delta: TimeInterval, configuration: Configuration) {
            guard value <= baseline + configuration.restBand else { return }
            guard delta > 0 else { return }
            let alpha = 1 - exp(-delta / configuration.baselineTimeConstant)
            baseline += (value - baseline) * Float(alpha)
        }

        /// Returns true when the channel fires. A candidate must be held for
        /// holdDuration, then the channel disarms until the gesture is released,
        /// and the cooldown must have passed since any channel last fired.
        mutating func evaluate(
            condition: Bool,
            at time: Date,
            lastFired: inout Date?,
            configuration: Configuration
        ) -> Bool {
            guard condition else {
                candidateStart = nil
                armed = true
                return false
            }
            guard armed else { return false }
            if candidateStart == nil {
                candidateStart = time
                return false
            }
            guard let start = candidateStart else { return false }
            guard time.timeIntervalSince(start) >= configuration.holdDuration else { return false }
            if let lastFiredTime = lastFired,
               time.timeIntervalSince(lastFiredTime) < configuration.cooldown {
                return false
            }
            lastFired = time
            armed = false
            candidateStart = nil
            return true
        }
    }

    private var winkLeft = Channel()
    private var winkRight = Channel()
    private var mouthLeft = Channel()
    private var mouthRight = Channel()
    private var lastUpdate: Date?
    /// Shared by every channel, so one face movement cannot turn two pages.
    private var lastFired: Date?
    private var baselinesSeeded = false

    /// Feed one frame of numbers. Returns a gesture when one completes,
    /// otherwise nil. The caller passes the time so tests can script it.
    mutating func update(with reading: BlendShapeReading, at time: Date) -> PageTurnGesture? {
        let delta = lastUpdate.map { time.timeIntervalSince($0) } ?? 0
        lastUpdate = time
        guard delta >= 0 else { return nil }

        if !baselinesSeeded {
            seedBaselines(from: reading)
            baselinesSeeded = true
            return nil
        }

        winkLeft.adaptBaseline(value: reading.eyeBlinkLeft, delta: delta, configuration: configuration)
        winkRight.adaptBaseline(value: reading.eyeBlinkRight, delta: delta, configuration: configuration)
        mouthLeft.adaptBaseline(value: reading.mouthLeft, delta: delta, configuration: configuration)
        mouthRight.adaptBaseline(value: reading.mouthRight, delta: delta, configuration: configuration)

        let winkRightActive = isWink(
            closedEye: reading.eyeBlinkRight,
            closedBaseline: winkRight.baseline,
            openEye: reading.eyeBlinkLeft
        )
        let winkLeftActive = isWink(
            closedEye: reading.eyeBlinkLeft,
            closedBaseline: winkLeft.baseline,
            openEye: reading.eyeBlinkRight
        )
        let mouthRightActive = isMouthShift(
            movedSide: reading.mouthRight,
            movedBaseline: mouthRight.baseline,
            otherSide: reading.mouthLeft
        )
        let mouthLeftActive = isMouthShift(
            movedSide: reading.mouthLeft,
            movedBaseline: mouthLeft.baseline,
            otherSide: reading.mouthRight
        )

        let rightWinkTurn: PageTurnGesture = isWinkSwapped ? .previousPage : .nextPage
        let leftWinkTurn: PageTurnGesture = isWinkSwapped ? .nextPage : .previousPage

        switch mode {
        case .mouth:
            if mouthRight.evaluate(condition: mouthRightActive, at: time, lastFired: &lastFired, configuration: configuration) {
                return .nextPage
            }
            if mouthLeft.evaluate(condition: mouthLeftActive, at: time, lastFired: &lastFired, configuration: configuration) {
                return .previousPage
            }
        case .wink:
            if winkRight.evaluate(condition: winkRightActive, at: time, lastFired: &lastFired, configuration: configuration) {
                return rightWinkTurn
            }
            if winkLeft.evaluate(condition: winkLeftActive, at: time, lastFired: &lastFired, configuration: configuration) {
                return leftWinkTurn
            }
        case .both:
            if winkRight.evaluate(condition: winkRightActive, at: time, lastFired: &lastFired, configuration: configuration) {
                return rightWinkTurn
            }
            if winkLeft.evaluate(condition: winkLeftActive, at: time, lastFired: &lastFired, configuration: configuration) {
                return leftWinkTurn
            }
            if mouthRight.evaluate(condition: mouthRightActive, at: time, lastFired: &lastFired, configuration: configuration) {
                return .nextPage
            }
            if mouthLeft.evaluate(condition: mouthLeftActive, at: time, lastFired: &lastFired, configuration: configuration) {
                return .previousPage
            }
        }
        return nil
    }

    /// Forget all baselines and re-arm every channel. Call when the face
    /// leaves the frame, tracking stops, or the user taps Reset Baseline.
    mutating func reset() {
        winkLeft = Channel()
        winkRight = Channel()
        mouthLeft = Channel()
        mouthRight = Channel()
        lastUpdate = nil
        lastFired = nil
        baselinesSeeded = false
    }

    private mutating func seedBaselines(from reading: BlendShapeReading) {
        winkLeft.baseline = reading.eyeBlinkLeft
        winkRight.baseline = reading.eyeBlinkRight
        mouthLeft.baseline = reading.mouthLeft
        mouthRight.baseline = reading.mouthRight
    }

    private func isWink(closedEye: Float, closedBaseline: Float, openEye: Float) -> Bool {
        (closedEye - closedBaseline) >= configuration.winkThresholdAboveBaseline
            && (closedEye - openEye) >= configuration.winkAsymmetryThreshold
    }

    private func isMouthShift(movedSide: Float, movedBaseline: Float, otherSide: Float) -> Bool {
        (movedSide - movedBaseline) >= configuration.mouthThresholdAboveBaseline
            && (movedSide - otherSide) >= configuration.mouthAsymmetryThreshold
    }
}
