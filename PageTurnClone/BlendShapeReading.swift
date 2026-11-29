import Foundation

/// One frame of face tracking data: the blend shape values Phase 0 displays
/// and feeds to the gesture recognizer. Every value is 0 to 1. This struct
/// uses no ARKit types, so tests and UI can use it without a camera.
struct BlendShapeReading {

    var jawOpen: Float = 0
    var mouthLeft: Float = 0
    var mouthRight: Float = 0
    var mouthSmileLeft: Float = 0
    var mouthSmileRight: Float = 0
    var eyeBlinkLeft: Float = 0
    var eyeBlinkRight: Float = 0
    var mouthPucker: Float = 0
    var cheekPuff: Float = 0
    var tongueOut: Float = 0

    /// The values Phase 0 shows on screen, in display order.
    var displayedValues: [(name: String, value: Float)] {
        [
            ("Jaw Open", jawOpen),
            ("Mouth Left", mouthLeft),
            ("Mouth Right", mouthRight),
            ("Mouth Smile Left", mouthSmileLeft),
            ("Mouth Smile Right", mouthSmileRight),
            ("Eye Blink Left", eyeBlinkLeft),
            ("Eye Blink Right", eyeBlinkRight),
            ("Mouth Pucker", mouthPucker),
            ("Cheek Puff", cheekPuff),
            ("Tongue Out", tongueOut),
        ]
    }
}
