import Foundation

/// Whether the app may use the camera, without any AVFoundation types.
enum CameraAccess: Equatable {
    case notAsked
    case allowed
    /// The person said no. They can change it in the Settings app.
    case denied
    /// Screen Time or a device profile blocks the camera.
    case restricted
}

/// Something that stopped the camera session itself.
enum TrackingProblem: Equatable {
    /// Another app or split screen has the camera. ARKit resumes on its own.
    case interrupted
    /// The session ended with an error and has to be started again.
    case failed
}

/// Decides whether the room is too dark, from ARKit's light estimate. Pure
/// logic. The two limits are apart so a light level near one of them does not
/// make the message flicker.
struct LightMonitor {

    /// ARKit calls about 1000 a well lit scene. These are first guesses, not
    /// yet tuned at a real music stand.
    static let darkBelow: Double = 150
    static let brightAbove: Double = 250

    private(set) var isTooDark: Bool = false

    mutating func update(ambientIntensity: Double) {
        if ambientIntensity < Self.darkBelow {
            isTooDark = true
        } else if ambientIntensity > Self.brightAbove {
            isTooDark = false
        }
    }
}

/// Why face gestures are not working right now, and what to do about it. The
/// reader shows one of these whenever a wink would be missed, so a gesture
/// never fails without a reason on screen.
enum FaceGuidance: Equatable {
    case unsupported
    case cameraOff
    case cameraRestricted
    case interrupted
    case failed
    case tooDark
    case faceLost

    enum Action: Equatable {
        case openSettings
        case tryAgain
    }

    /// The one message that matters most, or nil when gestures work. Causes
    /// come before symptoms: a camera that is off also loses the face.
    static func current(
        isSupported: Bool,
        access: CameraAccess,
        problem: TrackingProblem?,
        isFaceLost: Bool,
        isTooDark: Bool
    ) -> FaceGuidance? {
        guard isSupported else { return .unsupported }
        switch access {
        case .denied:
            return .cameraOff
        case .restricted:
            return .cameraRestricted
        case .notAsked, .allowed:
            break
        }
        switch problem {
        case .interrupted:
            return .interrupted
        case .failed:
            return .failed
        case nil:
            break
        }
        guard isFaceLost else { return nil }
        return isTooDark ? .tooDark : .faceLost
    }

    var title: String {
        switch self {
        case .unsupported:
            return "Face Tracking Is Not Supported Here"
        case .cameraOff:
            return "Camera Access Is Off"
        case .cameraRestricted:
            return "Camera Access Is Restricted"
        case .interrupted:
            return "Camera Paused"
        case .failed:
            return "Face Tracking Stopped"
        case .tooDark:
            return "Too Dark to See Your Face"
        case .faceLost:
            return "Face Not Detected"
        }
    }

    var detail: String {
        switch self {
        case .unsupported:
            return "Tap the page edges or swipe to turn pages."
        case .cameraOff:
            return "Turn on the camera in Settings to use face gestures. Taps and swipes still turn pages."
        case .cameraRestricted:
            return "Screen Time or a device profile blocks the camera. Taps and swipes still turn pages."
        case .interrupted:
            return "Another app may be using the camera. If the screen is split, go back to full screen."
        case .failed:
            return "The camera session ended. Taps and swipes still turn pages."
        case .tooDark:
            return "Turn on a light, or point your stand light toward your face."
        case .faceLost:
            return "Face the front camera, about an arm's length away, and check that nothing covers it."
        }
    }

    var symbol: String {
        switch self {
        case .unsupported, .cameraOff, .cameraRestricted:
            return "video.slash"
        case .interrupted:
            return "pause.circle"
        case .failed:
            return "exclamationmark.triangle"
        case .tooDark:
            return "lightbulb"
        case .faceLost:
            return "eye.slash"
        }
    }

    var action: Action? {
        switch self {
        case .cameraOff:
            return .openSettings
        case .failed:
            return .tryAgain
        case .unsupported, .cameraRestricted, .interrupted, .tooDark, .faceLost:
            return nil
        }
    }

    /// Lasting conditions show only beside the controls, so someone who plays
    /// with taps can hide them. Anything that can change in the middle of a
    /// piece stays on screen.
    var staysWhenControlsAreHidden: Bool {
        switch self {
        case .unsupported, .cameraOff, .cameraRestricted:
            return false
        case .interrupted, .failed, .tooDark, .faceLost:
            return true
        }
    }
}
