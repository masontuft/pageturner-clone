import SwiftUI
import UIKit

/// The first-launch screen: how page turns work, what the device needs, and
/// what the camera is for, before iOS asks for camera access.
///
/// There is one button. While the camera has not been asked for, it leads to
/// the system prompt, which is where the person says yes or no.
struct SetupView: View {
    @ObservedObject var faceInput: ReaderFaceInput
    let onFinish: () -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.large) {
                Text("Turn Pages with Your Face")
                    .font(.largeTitle.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)

                if isSupported {
                    row(
                        "Wink to Turn",
                        symbol: "eye",
                        text: "Wink your right eye for the next page and your left eye to go back. A normal blink does nothing. You can change this in Settings."
                    )
                    row(
                        "What You Need",
                        symbol: "ipad.and.iphone",
                        text: "An iPhone or iPad with Face ID, which uses the TrueDepth camera, or any model with an A12 Bionic chip or newer. This one works."
                    )
                    row(
                        "Your Camera Stays Private",
                        symbol: "lock",
                        text: "The camera only detects facial gestures, on this device. Nothing is recorded, saved, or sent anywhere."
                    )
                } else {
                    UnsupportedDeviceNotice()
                }
                row(
                    "Taps and Swipes Always Work",
                    symbol: "hand.tap",
                    text: "Tap the right or left edge of the page, or swipe. Tap the middle to show or hide the controls."
                )

                VStack(alignment: .leading, spacing: Spacing.medium) {
                    // Next to the button, so it is in view right after a no.
                    cameraOffNotice
                    if willAskForCamera {
                        Text("Next, iOS asks for camera access.")
                            .foregroundStyle(Palette.textMuted.color)
                    }
                    Button(buttonTitle) {
                        Task {
                            await continueSetup()
                        }
                    }
                    .buttonStyle(FilledButtonStyle())
                }
            }
            .font(.body)
            .frame(maxWidth: 560, alignment: .leading)
            .padding(Spacing.large)
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(Palette.text.color)
        .background(Palette.background.color)
    }

    private var isSupported: Bool {
        faceInput.tracker.isSupported
    }

    private var willAskForCamera: Bool {
        isSupported && faceInput.cameraAccess == .notAsked
    }

    private var isCameraBlocked: Bool {
        faceInput.cameraAccess == .denied || faceInput.cameraAccess == .restricted
    }

    private var buttonTitle: String {
        if !isSupported {
            return "Continue with Taps and Swipes"
        }
        return isCameraBlocked ? "Continue without the Camera" : "Continue"
    }

    /// Asks for the camera the first time. If the answer is no, the screen
    /// stays up and says so, and the next tap moves on.
    private func continueSetup() async {
        let wasAsking: Bool = willAskForCamera
        await faceInput.requestCameraIfNeeded()
        if wasAsking && isCameraBlocked {
            return
        }
        onFinish()
    }

    @ViewBuilder
    private var cameraOffNotice: some View {
        if isSupported && isCameraBlocked {
            GuidanceBanner(
                guidance: faceInput.cameraAccess == .restricted ? .cameraRestricted : .cameraOff,
                isCompact: false
            ) { (_: FaceGuidance.Action) in
                if let url: URL = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            }
        }
    }

    private func row(_ title: String, symbol: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.extraSmall) {
            Label(title, systemImage: symbol)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(text)
        }
    }
}
