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
