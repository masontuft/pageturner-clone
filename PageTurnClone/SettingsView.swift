import SwiftUI

/// Gesture choices, and the way to the face test screen.
struct SettingsView: View {
    @ObservedObject var tracker: FaceTracker
    @ObservedObject var faceInput: ReaderFaceInput
    let onGuidanceAction: (FaceGuidance.Action) -> Void
    /// Called with true while the face test is on screen, so the camera runs.
    let onTestingFace: (Bool) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                guidanceSection

                Section {
                    Picker("Gesture", selection: $tracker.gestureMode) {
                        Text("Wink").tag(GestureMode.wink)
                        Text("Mouth").tag(GestureMode.mouth)
                        Text("Both").tag(GestureMode.both)
                    }
                    .pickerStyle(.segmented)
                    Toggle("Swap Wink Directions", isOn: $tracker.isWinkSwapped)
                        .frame(minHeight: 44)
                } header: {
                    Text("Page Turns")
                } footer: {
                    Text(directionSummary)
                        .foregroundStyle(Palette.textMuted.color)
                }
                .listRowBackground(Palette.surface.color)

                Section {
                    VStack(alignment: .leading, spacing: Spacing.extraSmall) {
                        // A Slider's own label is not drawn, so the title is a separate Text.
                        Text("Movement Sensitivity")
                            .font(.subheadline)
                            .accessibilityHidden(true)
                        Slider(value: $tracker.gestureSensitivity, in: GestureSensitivity.range) {
                            Text("Movement Sensitivity")
                        } minimumValueLabel: {
                            Text("Low")
                        } maximumValueLabel: {
                            Text("High")
                        }
                        .frame(minHeight: 44)
                        .accessibilityValue(description(of: tracker.gestureSensitivity))
                    }
                    VStack(alignment: .leading, spacing: Spacing.extraSmall) {
                        Text("Hold Time Sensitivity")
                            .font(.subheadline)
                            .accessibilityHidden(true)
                        Slider(value: $tracker.gestureDurationSensitivity, in: GestureSensitivity.range) {
                            Text("Hold Time Sensitivity")
                        } minimumValueLabel: {
                            Text("Long")
                        } maximumValueLabel: {
                            Text("Short")
                        }
                        .frame(minHeight: 44)
                        .accessibilityValue(description(of: tracker.gestureDurationSensitivity))
                    }
                    Button("Reset to Standard") {
                        tracker.gestureSensitivity = GestureSensitivity.standard
                        tracker.gestureDurationSensitivity = GestureSensitivity.standard
                    }
                    .frame(minHeight: 44)
                    .disabled(isAtStandard)
                    NavigationLink("Calibrate Winks") {
                        calibration
                            .onAppear { onTestingFace(true) }
                            .onDisappear { onTestingFace(false) }
                    }
                    .frame(minHeight: 44)
                } header: {
                    Text("Sensitivity")
                } footer: {
                    Text("Calibrate Winks sets both sliders from your own winks. Movement is how far your eye must close. Raise it if winks are missed. Hold time is how long the wink must last. Move it toward Short if quick winks are missed. Lower either one if pages turn by accident.")
                        .foregroundStyle(Palette.textMuted.color)
                }
                .listRowBackground(Palette.surface.color)

                Section {
                    NavigationLink("Face Test") {
                        FaceTestView(tracker: tracker)
                            .onAppear { onTestingFace(true) }
                            .onDisappear { onTestingFace(false) }
                    }
                    .frame(minHeight: 44)
                } header: {
                    Text("Troubleshooting")
                }
                .listRowBackground(Palette.surface.color)
            }
            .scrollContentBackground(.hidden)
            .background(Palette.background.color)
            .foregroundStyle(Palette.text.color)
            .tint(Palette.text.color)
            .navigationTitle("Settings")
            .toolbar {
                Button("Done") { dismiss() }
            }
        }
    }

    /// Repeats a lasting camera problem here, where there is always room for the
    /// button that fixes it. A lost face is normal while looking at settings,
    /// so that is left out.
    @ViewBuilder
    private var guidanceSection: some View {
        if let guidance: FaceGuidance = faceInput.guidance,
           guidance == .failed || !guidance.staysWhenControlsAreHidden {
            Section {
                Text(guidance.detail)
                if let action: FaceGuidance.Action = guidance.action {
                    GuidanceActionButton(action: action, onAction: onGuidanceAction)
                }
            } header: {
                Text(guidance.title)
            }
            .listRowBackground(Palette.surface.color)
        }
    }

    /// The calibration screen, or the unsupported message where the camera
    /// cannot track a face. The simulator always gets the screen.
    @ViewBuilder
    private var calibration: some View {
#if targetEnvironment(simulator)
        WinkCalibrationView(tracker: tracker)
#else
        if tracker.isSupported {
            WinkCalibrationView(tracker: tracker)
        } else {
            UnsupportedDeviceView()
        }
#endif
    }

    private var isAtStandard: Bool {
        tracker.gestureSensitivity == GestureSensitivity.standard
            && tracker.gestureDurationSensitivity == GestureSensitivity.standard
    }

    private func description(of value: Float) -> String {
        let percent: Int = Int((value * 100).rounded())
        return value == GestureSensitivity.standard ? "standard" : "\(percent) percent"
    }

    private var directionSummary: String {
        let forward: String = tracker.isWinkSwapped ? "left" : "right"
        let back: String = tracker.isWinkSwapped ? "right" : "left"
        return "Wink your \(forward) eye to go forward and your \(back) eye to go back. A mouth shift right goes forward."
    }
}
