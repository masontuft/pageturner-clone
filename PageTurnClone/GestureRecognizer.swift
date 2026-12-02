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

/// How easily gestures fire, as one number from 0 to 1 on each of two sliders.
/// Sensitivity is how far an eye or the mouth must move: low asks for bigger
/// movements, high accepts smaller ones. Duration is how long the movement
/// must be held: low asks for a longer hold, high accepts a shorter one.
enum GestureSensitivity {
    static let range: ClosedRange<Float> = 0...1
    /// The thresholds and hold time the recognizer shipped with, for both sliders.
    static let standard: Float = 0.5

    static func clamped(_ value: Float) -> Float {
        min(max(value, range.lowerBound), range.upperBound)
    }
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

        /// This configuration with the thresholds scaled by sensitivity and the
        /// hold time scaled by duration sensitivity. Each scale is 1 at standard,
        /// so standard changes nothing.
        /// Sensitivity: lowest is thresholds x1.25, highest is x0.75.
        /// Duration: lowest is a 0.25 s hold, highest is 0.05 s.
        /// Cooldown and baseline are left alone, since they guard against double
        /// turns, not against missed gestures.
        func adjusted(forSensitivity sensitivity: Float, durationSensitivity: Float) -> Configuration {
            let thresholdOffset: Float = GestureSensitivity.standard - GestureSensitivity.clamped(sensitivity)
            let holdOffset: Double = Double(GestureSensitivity.standard - GestureSensitivity.clamped(durationSensitivity))
            let thresholdScale: Float = 1 + thresholdOffset * 0.5
            let holdScale: Double = 1 + holdOffset * (4.0 / 3.0)
            var adjusted: Configuration = self
            adjusted.winkThresholdAboveBaseline *= thresholdScale
            adjusted.winkAsymmetryThreshold *= thresholdScale
            adjusted.mouthThresholdAboveBaseline *= thresholdScale
            adjusted.mouthAsymmetryThreshold *= thresholdScale
            adjusted.holdDuration *= holdScale
            return adjusted
        }
    }

    /// The standard values. Sensitivity scales these into the live ones.
    var configuration = Configuration()
    /// How far a gesture must move, 0 to 1, where 0.5 is standard.
    var sensitivity: Float = GestureSensitivity.standard
    /// How long a gesture must be held, 0 to 1, where 0.5 is standard.
    var durationSensitivity: Float = GestureSensitivity.standard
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

    /// The values in force this frame, after sensitivity.
    private var activeConfiguration: Configuration {
        configuration.adjusted(forSensitivity: sensitivity, durationSensitivity: durationSensitivity)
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
        let activeConfiguration: Configuration = self.activeConfiguration
        let delta = lastUpdate.map { time.timeIntervalSince($0) } ?? 0
        lastUpdate = time
        guard delta >= 0 else { return nil }

        if !baselinesSeeded {
            seedBaselines(from: reading)
            baselinesSeeded = true
            return nil
        }

        winkLeft.adaptBaseline(value: reading.eyeBlinkLeft, delta: delta, configuration: activeConfiguration)
        winkRight.adaptBaseline(value: reading.eyeBlinkRight, delta: delta, configuration: activeConfiguration)
        mouthLeft.adaptBaseline(value: reading.mouthLeft, delta: delta, configuration: activeConfiguration)
        mouthRight.adaptBaseline(value: reading.mouthRight, delta: delta, configuration: activeConfiguration)

        let winkRightActive = isWink(
            closedEye: reading.eyeBlinkRight,
            closedBaseline: winkRight.baseline,
            openEye: reading.eyeBlinkLeft,
            configuration: activeConfiguration
        )
        let winkLeftActive = isWink(
            closedEye: reading.eyeBlinkLeft,
            closedBaseline: winkLeft.baseline,
            openEye: reading.eyeBlinkRight,
            configuration: activeConfiguration
        )
        let mouthRightActive = isMouthShift(
            movedSide: reading.mouthRight,
            movedBaseline: mouthRight.baseline,
            otherSide: reading.mouthLeft,
            configuration: activeConfiguration
        )
        let mouthLeftActive = isMouthShift(
            movedSide: reading.mouthLeft,
            movedBaseline: mouthLeft.baseline,
            otherSide: reading.mouthRight,
            configuration: activeConfiguration
        )

        let rightWinkTurn: PageTurnGesture = isWinkSwapped ? .previousPage : .nextPage
        let leftWinkTurn: PageTurnGesture = isWinkSwapped ? .nextPage : .previousPage

        switch mode {
        case .mouth:
            if mouthRight.evaluate(condition: mouthRightActive, at: time, lastFired: &lastFired, configuration: activeConfiguration) {
                return .nextPage
            }
            if mouthLeft.evaluate(condition: mouthLeftActive, at: time, lastFired: &lastFired, configuration: activeConfiguration) {
                return .previousPage
            }
        case .wink:
            if winkRight.evaluate(condition: winkRightActive, at: time, lastFired: &lastFired, configuration: activeConfiguration) {
                return rightWinkTurn
            }
            if winkLeft.evaluate(condition: winkLeftActive, at: time, lastFired: &lastFired, configuration: activeConfiguration) {
                return leftWinkTurn
            }
        case .both:
            if winkRight.evaluate(condition: winkRightActive, at: time, lastFired: &lastFired, configuration: activeConfiguration) {
                return rightWinkTurn
            }
            if winkLeft.evaluate(condition: winkLeftActive, at: time, lastFired: &lastFired, configuration: activeConfiguration) {
                return leftWinkTurn
            }
            if mouthRight.evaluate(condition: mouthRightActive, at: time, lastFired: &lastFired, configuration: activeConfiguration) {
                return .nextPage
            }
            if mouthLeft.evaluate(condition: mouthLeftActive, at: time, lastFired: &lastFired, configuration: activeConfiguration) {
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

    private func isWink(closedEye: Float, closedBaseline: Float, openEye: Float, configuration: Configuration) -> Bool {
        (closedEye - closedBaseline) >= configuration.winkThresholdAboveBaseline
            && (closedEye - openEye) >= configuration.winkAsymmetryThreshold
    }

    private func isMouthShift(movedSide: Float, movedBaseline: Float, otherSide: Float, configuration: Configuration) -> Bool {
        (movedSide - movedBaseline) >= configuration.mouthThresholdAboveBaseline
            && (movedSide - otherSide) >= configuration.mouthAsymmetryThreshold
    }
}
