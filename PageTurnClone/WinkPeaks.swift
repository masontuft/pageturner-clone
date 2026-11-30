import Foundation

/// The highest wink values seen since the last reset. Nobody can read live
/// numbers while winking, so these hold on to them.
struct WinkPeaks: Equatable {

    var eyeBlinkLeft: Float = 0
    var eyeBlinkRight: Float = 0
    /// The most the left eye was closed beyond the right eye.
    var leftWinkGap: Float = 0
    /// The most the right eye was closed beyond the left eye.
    var rightWinkGap: Float = 0

    mutating func record(_ reading: BlendShapeReading) {
        eyeBlinkLeft = max(eyeBlinkLeft, reading.eyeBlinkLeft)
        eyeBlinkRight = max(eyeBlinkRight, reading.eyeBlinkRight)
        leftWinkGap = max(leftWinkGap, reading.eyeBlinkLeft - reading.eyeBlinkRight)
        rightWinkGap = max(rightWinkGap, reading.eyeBlinkRight - reading.eyeBlinkLeft)
    }

    /// The values the debug screen shows, in display order.
    var displayedValues: [(name: String, value: Float)] {
        [
            ("Left Eye Peak", eyeBlinkLeft),
            ("Right Eye Peak", eyeBlinkRight),
            ("Left Wink Gap", leftWinkGap),
            ("Right Wink Gap", rightWinkGap),
        ]
    }
}
