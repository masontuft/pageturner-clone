import AVFoundation

/// Reads and asks for camera access. The two closures let tests stand in for
/// the system prompt.
struct CameraPermission {
    let currentAccess: () -> CameraAccess
    let request: () async -> Void

    static let live: CameraPermission = CameraPermission(
        currentAccess: { () -> CameraAccess in
            access(from: AVCaptureDevice.authorizationStatus(for: .video))
        },
        request: { () async -> Void in
            _ = await AVCaptureDevice.requestAccess(for: .video)
        }
    )

    static func access(from status: AVAuthorizationStatus) -> CameraAccess {
        switch status {
        case .authorized:
            return .allowed
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        case .notDetermined:
            return .notAsked
        @unknown default:
            return .denied
        }
    }
}
