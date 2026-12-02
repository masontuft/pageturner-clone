import SwiftUI

/// Gesture choices, and the way to the face test screen.
struct SettingsView: View {
    @ObservedObject var tracker: FaceTracker
    /// Called with true while the face test is on screen, so the camera runs.
    let onTestingFace: (Bool) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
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
                    Slider(value: $tracker.gestureSensitivity, in: GestureSensitivity.range) {
                        Text("Gesture Sensitivity")
                    } minimumValueLabel: {
                        Text("Low")
                    } maximumValueLabel: {
                        Text("High")
                    }
                    .frame(minHeight: 44)
                    .accessibilityValue(sensitivityDescription)
                    Button("Reset to Standard") {
                        tracker.gestureSensitivity = GestureSensitivity.standard
                    }
                    .frame(minHeight: 44)
                    .disabled(tracker.gestureSensitivity == GestureSensitivity.standard)
                } header: {
                    Text("Sensitivity")
                } footer: {
                    Text("Raise it if winks are missed. Lower it if pages turn by accident. Currently \(sensitivityDescription).")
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

    private var sensitivityDescription: String {
        let percent: Int = Int((tracker.gestureSensitivity * 100).rounded())
        return tracker.gestureSensitivity == GestureSensitivity.standard ? "standard" : "\(percent) percent"
    }

    private var directionSummary: String {
        let forward: String = tracker.isWinkSwapped ? "left" : "right"
        let back: String = tracker.isWinkSwapped ? "right" : "left"
        return "Wink your \(forward) eye to go forward and your \(back) eye to go back. A mouth shift right goes forward."
    }
}
