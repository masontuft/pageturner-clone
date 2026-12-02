import Foundation

/// Learns how one person winks and turns that into the two slider positions.
/// Pure logic: it takes blend shape readings with times, so tests drive it
/// with scripted numbers and no camera, the same way as GestureRecognizer.
///
/// The person rests for a moment so the calibrator learns each eye's resting
/// value, then winks the right eye and then the left eye, a few times each.
/// For every wink it keeps the peak and the frames. The weakest and shortest
/// winks decide the result, because both eyes share one threshold and one
/// hold time. The result is checked by replaying every recorded wink through
/// the real recognizer, so a result that would miss one of them is loosened
/// until it fits, or reported as not fitting.
///
/// Calibration only ever loosens. It never sets a slider stricter than
/// standard, since the goal is winks that register, not fewer of them.
struct WinkCalibrator {

    enum Eye: Equatable {
        case left
        case right
    }

    /// One wink the person is asked for. `number` starts at 1 for each eye.
    struct Step: Equatable {
        let eye: Eye
        let number: Int
    }

    enum Phase: Equatable {
        /// Learning each eye's resting value.
        case resting
        case winking(Step)
        case finished
    }

    /// Why the latest movement was not counted, for the screen to say.
    enum Note: Equatable {
        /// The face moved during the rest, so the rest started over.
        case holdStill
        /// Both eyes closed together.
        case blink
        /// The other eye winked.
        case wrongEye
        /// The wink was too light to measure.
        case tooWeak
        /// The wink was too brief to measure.
        case tooBrief
        /// The eye stayed closed for several seconds.
        case heldTooLong
    }

    enum Warning: Equatable {
        /// Even the highest sensitivity is needed, so winks are light.
        case winksAreWeak
        /// The shortest wink is shorter than the shortest hold time.
        case winksAreShort
        /// No slider position makes every recorded wink register.
        case couldNotFit
    }

    struct Result: Equatable {
        /// Slider positions, 0 to 1, ready to give to the tracker.
        let sensitivity: Float
        let durationSensitivity: Float
        /// The lightest wink, as how far it rose above rest.
        let weakestRise: Float
        /// The smallest gap between the winking eye and the other eye.
        let weakestGap: Float
        /// The shortest time any wink stayed past the chosen threshold.
        let shortestRun: TimeInterval
        let warnings: [Warning]
        /// True when every recorded wink fires with these sliders.
        let didFit: Bool

        /// The hold time these sliders give, in seconds.
        var holdSeconds: TimeInterval {
            GestureRecognizer.Configuration()
                .adjusted(forSensitivity: sensitivity, durationSensitivity: durationSensitivity)
                .holdDuration
        }
    }

    /// The numbers behind the decisions, in one place so they can be tuned
    /// against real winks without touching the logic.
    struct Tuning {
        /// How long the face rests before the baseline is taken.
        var restDuration: TimeInterval = 1.0
        /// The most either eye may move during the rest.
        var restSpread: Float = 0.15
        /// A wink starts when the eye rises this far above rest...
        var startRise: Float = 0.15
        /// ...and is this far ahead of the other eye.
        var startGap: Float = 0.10
        /// A wink ends when the eye falls back below this rise.
        var endRise: Float = 0.08
        /// A wink must peak at least this far above rest, and this far ahead.
        var minimumPeakRise: Float = 0.2
        var minimumPeakGap: Float = 0.15
        /// Shorter than this is noise, longer than this is an eye held shut.
        var minimumDuration: TimeInterval = 0.04
        var maximumDuration: TimeInterval = 3.0
        /// The threshold is set to this fraction of the weakest wink...
        var thresholdMargin: Float = 0.7
        /// ...and the hold time to this fraction of the shortest.
        var holdMargin: Double = 0.6
        /// The shortest hold time the duration slider can reach.
        var shortestHold: TimeInterval = 0.05
    }

    private struct Frame {
        let offset: TimeInterval
        let reading: BlendShapeReading
    }

    private struct RecordedWink {
        let eye: Eye
        let frames: [Frame]
        let peakRise: Float
        let peakGap: Float
    }

    private(set) var phase: Phase = .resting
    private(set) var lastNote: Note?
    private(set) var result: Result?

    let tuning: Tuning
    private let steps: [Step]
    private var stepIndex: Int = 0
    private var restStart: Date?
    private var restReadings: [BlendShapeReading] = []
    private var baselineLeft: Float = 0
    private var baselineRight: Float = 0
    private var activeFrames: [Frame]?
    /// Set when an eye was held shut too long, so the rest of that closure
    /// cannot start a new wink. Cleared when the eye opens.
    private var mustRelease: Bool = false
    private var winks: [RecordedWink] = []

    /// Right winks first, then left, since forward is the right eye by default.
    init(winksPerEye: Int = 3, tuning: Tuning = Tuning()) {
        self.tuning = tuning
        let count: Int = max(1, winksPerEye)
        var steps: [Step] = []
        for eye: Eye in [.right, .left] {
            for number: Int in 1...count {
                steps.append(Step(eye: eye, number: number))
            }
        }
        self.steps = steps
    }

    var completedWinks: Int { winks.count }
    var totalWinks: Int { steps.count }

    /// Feed one frame. Call it for every reading while the screen is up.
    mutating func add(_ reading: BlendShapeReading, at time: Date) {
        switch phase {
        case .resting:
            addRestingFrame(reading, at: time)
        case .winking(let step):
            addWinkingFrame(reading, at: time, step: step)
        case .finished:
            break
        }
    }

    /// Start over, for example when the face leaves the frame.
    mutating func restart() {
        phase = .resting
        lastNote = nil
        result = nil
        stepIndex = 0
        restStart = nil
        restReadings = []
        activeFrames = nil
        mustRelease = false
        winks = []
    }

    // MARK: - Resting

    private mutating func addRestingFrame(_ reading: BlendShapeReading, at time: Date) {
        if restStart == nil {
            restStart = time
        }
        restReadings.append(reading)

        let lefts: [Float] = restReadings.map { $0.eyeBlinkLeft }
        let rights: [Float] = restReadings.map { $0.eyeBlinkRight }
        let leftSpread: Float = (lefts.max() ?? 0) - (lefts.min() ?? 0)
        let rightSpread: Float = (rights.max() ?? 0) - (rights.min() ?? 0)
        if max(leftSpread, rightSpread) > tuning.restSpread {
            restStart = time
            restReadings = [reading]
            lastNote = .holdStill
            return
        }

        guard let start = restStart, time.timeIntervalSince(start) >= tuning.restDuration else { return }
        baselineLeft = lefts.reduce(0, +) / Float(lefts.count)
        baselineRight = rights.reduce(0, +) / Float(rights.count)
        lastNote = nil
        phase = .winking(steps[0])
    }

    // MARK: - Winking

    private mutating func addWinkingFrame(_ reading: BlendShapeReading, at time: Date, step: Step) {
        let frame: Frame = Frame(offset: time.timeIntervalSinceReferenceDate, reading: reading)
        let rise: Float = self.rise(of: step.eye, in: reading)
        let otherEye: Eye = step.eye == .right ? .left : .right
        let otherRise: Float = self.rise(of: otherEye, in: reading)
        let gap: Float = value(of: step.eye, in: reading) - value(of: otherEye, in: reading)

        if mustRelease {
            if rise < tuning.endRise {
                mustRelease = false
            }
            return
        }

        if var frames = activeFrames {
            frames.append(frame)
            let duration: TimeInterval = frame.offset - frames[0].offset
            if rise < tuning.endRise || duration > tuning.maximumDuration {
                activeFrames = nil
                finishWink(frames: frames, step: step, wasHeldTooLong: duration > tuning.maximumDuration)
            } else {
                activeFrames = frames
            }
            return
        }

        if rise >= tuning.startRise && gap >= tuning.startGap {
            activeFrames = [frame]
        } else if otherRise >= tuning.startRise && -gap >= tuning.startGap {
            lastNote = .wrongEye
        } else if rise >= tuning.startRise && otherRise >= tuning.startRise {
            lastNote = .blink
        }
    }

    private mutating func finishWink(frames: [Frame], step: Step, wasHeldTooLong: Bool) {
        if wasHeldTooLong {
            lastNote = .heldTooLong
            mustRelease = true
            return
        }
        let otherEye: Eye = step.eye == .right ? .left : .right
        let rises: [Float] = frames.map { rise(of: step.eye, in: $0.reading) }
        let gaps: [Float] = frames.map { value(of: step.eye, in: $0.reading) - value(of: otherEye, in: $0.reading) }
        let peakRise: Float = rises.max() ?? 0
        let peakGap: Float = gaps.max() ?? 0
        let duration: TimeInterval = (frames.last?.offset ?? 0) - (frames.first?.offset ?? 0)

        if duration < tuning.minimumDuration {
            lastNote = .tooBrief
            return
        }
        if peakRise < tuning.minimumPeakRise || peakGap < tuning.minimumPeakGap {
            lastNote = .tooWeak
            return
        }

        winks.append(RecordedWink(eye: step.eye, frames: frames, peakRise: peakRise, peakGap: peakGap))
        lastNote = nil
        stepIndex += 1
        if stepIndex < steps.count {
            phase = .winking(steps[stepIndex])
        } else {
            result = makeResult()
            phase = .finished
        }
    }

    // MARK: - The result

    private func makeResult() -> Result {
        let base: GestureRecognizer.Configuration = GestureRecognizer.Configuration()
        var warnings: [Warning] = []
        let weakestRise: Float = winks.map { $0.peakRise }.min() ?? 0
        let weakestGap: Float = winks.map { $0.peakGap }.min() ?? 0

        // Thresholds: a fraction of the weakest wink, never stricter than standard.
        let neededScale: Float = min(
            tuning.thresholdMargin * weakestRise / base.winkThresholdAboveBaseline,
            tuning.thresholdMargin * weakestGap / base.winkAsymmetryThreshold
        )
        if neededScale < 0.75 {
            warnings.append(.winksAreWeak)
        }
        var sensitivity: Float = Self.sensitivity(forThresholdScale: min(neededScale, 1))

        // Hold time: a fraction of the shortest run past those thresholds.
        let thresholds: GestureRecognizer.Configuration = base.adjusted(
            forSensitivity: sensitivity,
            durationSensitivity: GestureSensitivity.standard
        )
        let shortestRun: TimeInterval = winks.map { longestRun(of: $0, with: thresholds) }.min() ?? 0
        if shortestRun < tuning.shortestHold {
            warnings.append(.winksAreShort)
        }
        let wantedHold: TimeInterval = tuning.holdMargin * shortestRun
        let hold: TimeInterval = min(max(wantedHold, tuning.shortestHold), base.holdDuration)
        var duration: Float = Self.durationSensitivity(forHold: hold, standardHold: base.holdDuration)

        // Check against the real recognizer. If a wink would miss, loosen the
        // hold first, then the thresholds, and stop when nothing is left to loosen.
        while !allWinksFire(sensitivity: sensitivity, duration: duration) {
            if duration < 1 {
                duration = min(duration + 0.05, 1)
            } else if sensitivity < 1 {
                sensitivity = min(sensitivity + 0.05, 1)
            } else {
                break
            }
        }
        let didFit: Bool = allWinksFire(sensitivity: sensitivity, duration: duration)
        if !didFit {
            warnings.append(.couldNotFit)
        }

        return Result(
            sensitivity: sensitivity,
            durationSensitivity: duration,
            weakestRise: weakestRise,
            weakestGap: weakestGap,
            shortestRun: shortestRun,
            warnings: warnings,
            didFit: didFit
        )
    }

    /// The inverse of the threshold scale in GestureRecognizer.Configuration:
    /// scale = 1 + (0.5 - slider) * 0.5.
    private static func sensitivity(forThresholdScale scale: Float) -> Float {
        GestureSensitivity.clamped(GestureSensitivity.standard - (scale - 1) * 2)
    }

    /// The inverse of the hold scale: scale = 1 + (0.5 - slider) * 4/3.
    private static func durationSensitivity(forHold hold: TimeInterval, standardHold: TimeInterval) -> Float {
        let scale: Double = hold / standardHold
        let position: Double = Double(GestureSensitivity.standard) - (scale - 1) * 0.75
        return GestureSensitivity.clamped(Float(position))
    }

    /// The longest stretch one wink stayed past the recognizer's own test for a wink.
    private func longestRun(of wink: RecordedWink, with configuration: GestureRecognizer.Configuration) -> TimeInterval {
        let otherEye: Eye = wink.eye == .right ? .left : .right
        var runStart: TimeInterval?
        var longest: TimeInterval = 0
        for frame in wink.frames {
            let rise: Float = self.rise(of: wink.eye, in: frame.reading)
            let gap: Float = value(of: wink.eye, in: frame.reading) - value(of: otherEye, in: frame.reading)
            if rise >= configuration.winkThresholdAboveBaseline && gap >= configuration.winkAsymmetryThreshold {
                let start: TimeInterval = runStart ?? frame.offset
                runStart = start
                longest = max(longest, frame.offset - start)
            } else {
                runStart = nil
            }
        }
        return longest
    }

    private func allWinksFire(sensitivity: Float, duration: Float) -> Bool {
        winks.allSatisfy { replay($0, sensitivity: sensitivity, duration: duration) }
    }

    /// Feed a rest, then the recorded wink, then another rest, to a fresh
    /// recognizer. True when it turns exactly one page, the expected way.
    private func replay(_ wink: RecordedWink, sensitivity: Float, duration: Float) -> Bool {
        var recognizer: GestureRecognizer = GestureRecognizer()
        recognizer.mode = .wink
        recognizer.sensitivity = sensitivity
        recognizer.durationSensitivity = duration

        let rest: BlendShapeReading = BlendShapeReading(eyeBlinkLeft: baselineLeft, eyeBlinkRight: baselineRight)
        let frameLength: TimeInterval = 1.0 / 60.0
        var events: [PageTurnGesture] = []
        func feed(_ reading: BlendShapeReading, at seconds: TimeInterval) {
            if let event: PageTurnGesture = recognizer.update(with: reading, at: Date(timeIntervalSinceReferenceDate: seconds)) {
                events.append(event)
            }
        }

        var seconds: TimeInterval = 0
        while seconds < 1.0 {
            feed(rest, at: seconds)
            seconds += frameLength
        }
        let firstOffset: TimeInterval = wink.frames.first?.offset ?? 0
        let lastOffset: TimeInterval = wink.frames.last?.offset ?? 0
        for frame in wink.frames {
            feed(frame.reading, at: 1.0 + frame.offset - firstOffset)
        }
        let endSeconds: TimeInterval = 1.0 + lastOffset - firstOffset
        seconds = endSeconds + frameLength
        while seconds < endSeconds + 1.0 {
            feed(rest, at: seconds)
            seconds += frameLength
        }

        let expected: PageTurnGesture = wink.eye == .right ? .nextPage : .previousPage
        return events == [expected]
    }

    // MARK: - Readings

    private func value(of eye: Eye, in reading: BlendShapeReading) -> Float {
        eye == .right ? reading.eyeBlinkRight : reading.eyeBlinkLeft
    }

    private func rise(of eye: Eye, in reading: BlendShapeReading) -> Float {
        value(of: eye, in: reading) - (eye == .right ? baselineRight : baselineLeft)
    }
}
