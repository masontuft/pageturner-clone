import Foundation

/// One made-up frame of face data, with the time it happens relative to the
/// start of its script.
struct SimulatedFrame {
    let offset: TimeInterval
    let reading: BlendShapeReading
}

/// Scripted faces for testing without a camera. Each case produces the same
/// kind of numbers ARKit would, so the real recognizer decides what they mean.
enum SimulatedGesture: CaseIterable {
    case blink
    case winkLeft
    case winkRight
    case mouthLeft
    case mouthRight

    var title: String {
        switch self {
        case .blink:
            return "Blink"
        case .winkLeft:
            return "Wink Left"
        case .winkRight:
            return "Wink Right"
        case .mouthLeft:
            return "Mouth Left"
        case .mouthRight:
            return "Mouth Right"
        }
    }

    /// Rest, hold the gesture, then return to rest, at 60 frames per second.
    /// The hold is 24 frames (0.4 s), longer than the recognizer requires, so
    /// a blink is rejected because both eyes move, not because it was short.
    var frames: [SimulatedFrame] {
        let restFrameCount: Int = 30
        let holdFrameCount: Int = 24
        let releaseFrameCount: Int = 12
        let totalFrameCount: Int = restFrameCount + holdFrameCount + releaseFrameCount

        return (0..<totalFrameCount).map { (index: Int) -> SimulatedFrame in
            let isHolding: Bool = index >= restFrameCount && index < restFrameCount + holdFrameCount
            return SimulatedFrame(
                offset: TimeInterval(index) / 60.0,
                reading: isHolding ? heldReading : Self.restingReading
            )
        }
    }

    private static var restingReading: BlendShapeReading {
        BlendShapeReading(eyeBlinkLeft: 0.1, eyeBlinkRight: 0.1)
    }

    private var heldReading: BlendShapeReading {
        var reading: BlendShapeReading = Self.restingReading
        switch self {
        case .blink:
            reading.eyeBlinkLeft = 0.85
            reading.eyeBlinkRight = 0.85
        case .winkLeft:
            reading.eyeBlinkLeft = 0.85
        case .winkRight:
            reading.eyeBlinkRight = 0.85
        case .mouthLeft:
            reading.mouthLeft = 0.8
        case .mouthRight:
            reading.mouthRight = 0.8
        }
        return reading
    }
}

/// A whole calibration as scripted frames, so the calibration screen can be
/// tried in the simulator: a rest, then three right winks and three left.
enum SimulatedCalibration {

    static var frames: [SimulatedFrame] {
        let resting: Float = 0.1
        let peaks: [Float] = [0.85, 0.8, 0.9, 0.85, 0.8, 0.9]
        var readings: [BlendShapeReading] = Array(
            repeating: BlendShapeReading(eyeBlinkLeft: resting, eyeBlinkRight: resting),
            count: 72
        )
        for (index, peak): (Int, Float) in peaks.enumerated() {
            let isRight: Bool = index < 3
            var values: [Float] = [0.3, 0.55, 0.75].map { (fraction: Float) -> Float in
                resting + (peak - resting) * fraction
            }
            values.append(contentsOf: Array(repeating: peak, count: 18))
            values.append(contentsOf: [0.75, 0.55, 0.3].map { (fraction: Float) -> Float in
                resting + (peak - resting) * fraction
            })
            for value in values {
                readings.append(isRight
                    ? BlendShapeReading(eyeBlinkLeft: resting, eyeBlinkRight: value)
                    : BlendShapeReading(eyeBlinkLeft: value, eyeBlinkRight: resting))
            }
            readings.append(contentsOf: Array(
                repeating: BlendShapeReading(eyeBlinkLeft: resting, eyeBlinkRight: resting),
                count: 18
            ))
        }
        return readings.enumerated().map { (index: Int, reading: BlendShapeReading) -> SimulatedFrame in
            SimulatedFrame(offset: TimeInterval(index) / 60.0, reading: reading)
        }
    }
}

