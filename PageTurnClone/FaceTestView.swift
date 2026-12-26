import SwiftUI

/// The face test screen from Phase 0. The reader owns the camera and starts
/// it for this screen, so both share one session. Shows either the debug view
/// or the unsupported-device message. The simulator gets the message too, with
/// buttons under it that stand in for the camera.
struct FaceTestView: View {
    let tracker: FaceTracker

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
    }
}

/// Says that this device cannot track a face and that the app still works.
/// Used on the setup screen, the face test, and the calibration screen.
struct UnsupportedDeviceNotice: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Label(FaceGuidance.unsupported.title, systemImage: FaceGuidance.unsupported.symbol)
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Text("Face gestures need a physical iPhone or iPad with Face ID, which uses the TrueDepth camera, or any model with an A12 Bionic chip or newer.")
#if targetEnvironment(simulator)
            Text("The Simulator cannot track a face.")
#endif
            Text("You can still read your music here. Tap the page edges or swipe to turn pages.")
        }
        .font(.body)
        .padding(Spacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(StatusPanel())
    }
}

/// The notice as a whole screen, shown when
/// ARFaceTrackingConfiguration.isSupported is false.
struct UnsupportedDeviceView: View {
    var body: some View {
        ScrollView {
            UnsupportedDeviceNotice()
                .frame(maxWidth: 560)
                .padding(Spacing.large)
                .frame(maxWidth: .infinity)
        }
        .background(Palette.background.color)
    }
}
