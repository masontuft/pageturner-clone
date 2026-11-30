import SwiftUI

/// The face test screen from Phase 0. Starts the face tracking session when
/// it appears, stops it when it disappears or the app backgrounds, and shows
/// either the debug view or the unsupported-device message. The simulator
/// always gets the debug view, which has buttons that stand in for the camera.
struct FaceTestView: View {
    @StateObject private var tracker = FaceTracker()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
#if targetEnvironment(simulator)
            DebugView(tracker: tracker)
#else
            if tracker.isSupported {
                DebugView(tracker: tracker)
            } else {
                UnsupportedDeviceView()
            }
#endif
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

/// Shown on a real device when ARFaceTrackingConfiguration.isSupported is
/// false, as it is on devices older than the A12 Bionic chip.
struct UnsupportedDeviceView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Face Tracking Not Supported")
                    .font(.title2)
                Text("Face tracking cannot run here. It needs a physical iPhone or iPad with an A12 Bionic chip or newer.")
                Text("Run this app on a supported device to see live blend shape values.")
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
    }
}
