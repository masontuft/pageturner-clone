import SwiftUI

/// Phase 0 root view. Starts the face tracking session when it appears,
/// stops it when it disappears or the app backgrounds, and shows either
/// the debug view or the unsupported-device message.
struct ContentView: View {
    @StateObject private var tracker = FaceTracker()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if tracker.isSupported {
                DebugView(tracker: tracker)
            } else {
                UnsupportedDeviceView()
            }
        }
        .onAppear {
            tracker.start()
        }
        .onDisappear {
            tracker.stop()
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                tracker.start()
            case .background:
                tracker.stop()
            default:
                break
            }
        }
    }
}

/// Shown on devices with no TrueDepth camera. Face tracking cannot run
/// there, and ARFaceTrackingConfiguration.isSupported is false.
struct UnsupportedDeviceView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Face Tracking Not Supported")
                    .font(.title2)
                Text("This device has no TrueDepth camera, so face tracking cannot run here. It needs an iPhone X or newer, or an iPad Pro with Face ID.")
                Text("Run this app on a device with Face ID to see live blend shape values.")
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
    }
}
