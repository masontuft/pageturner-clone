import SwiftUI

/// Phase 0 debug screen: live blend shape values, the resting baseline
/// for each tracked value, the last detected gesture, and the controls to
/// change gesture mode, reset the baseline, and pause tracking.
///
/// Layout follows the ui-design-mobile skill: one scrolling column that
/// works in portrait and landscape, system text styles so Dynamic Type
/// works, and controls at least 44 pt tall.
struct DebugView: View {
    @ObservedObject var tracker: FaceTracker
    @State private var isPaused: Bool = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
#if targetEnvironment(simulator)
                UnsupportedDeviceNotice()
#endif
                statusSection
#if targetEnvironment(simulator)
                // Above Last Gesture, so the buttons do not move when
                // its text changes height.
                simulatorSection
#endif
                gestureSection
                modeSection
                winkPeaksSection
                blendShapesSection
                controlsSection
                privacyNote
            }
            .padding()
        }
        .foregroundStyle(Palette.text.color)
        .tint(Palette.text.color)
        .background(Palette.background.color)
        .navigationTitle("Face Tracking Test")
    }

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tracking Status")
                .font(.headline)
            // The words and the symbol both change, so color is not the signal.
            Label(
                tracker.faceDetected ? "Face Detected" : "No Face in Frame",
                systemImage: tracker.faceDetected ? "checkmark.circle.fill" : "eye.slash"
            )
            Text("Keep your face in front of the camera. If you turn away, tracking stops and the gesture detector resets.")
                .font(.footnote)
                .foregroundStyle(Palette.textMuted.color)
        }
    }

    private var gestureSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Last Gesture")
                .font(.headline)
            if let gesture = tracker.lastGesture, let time = tracker.lastGestureAt {
                Text(gesture == .nextPage ? "Next Page" : "Previous Page")
                    .font(.title3)
                Text("Detected at \(time, style: .time)")
                    .font(.footnote)
                    .foregroundStyle(Palette.textMuted.color)
            } else {
                Text("None yet. Try a wink or a mouth shift.")
                    .foregroundStyle(Palette.textMuted.color)
            }
            Text("This screen only tests detection. Gestures here do not turn pages.")
                .font(.footnote)
                .foregroundStyle(Palette.textMuted.color)
        }
    }

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Gesture Mode")
                .font(.headline)
            Picker("Gesture Mode", selection: $tracker.gestureMode) {
                Text("Mouth").tag(GestureMode.mouth)
                Text("Wink").tag(GestureMode.wink)
                Text("Both").tag(GestureMode.both)
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("Gesture mode")
        }
    }

#if targetEnvironment(simulator)
    private var simulatorSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Simulated Gestures")
                .font(.headline)
            Text("The simulator has no face tracking. Each button feeds made-up values to the real detector. Gesture Mode still applies.")
                .font(.footnote)
                .foregroundStyle(Palette.textMuted.color)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140))], spacing: 8) {
                ForEach(SimulatedGesture.allCases, id: \.self) { gesture in
                    Button {
                        Task {
                            await tracker.play(gesture)
                        }
                    } label: {
                        Text(gesture.title)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .disabled(tracker.isSimulating)
                }
            }
        }
    }
#endif

    private var winkPeaksSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Wink Peaks")
                .font(.headline)
            Text("The highest values since the last reset. Reset, wink one eye, then read them. A gap is how much more one eye closed than the other.")
                .font(.footnote)
                .foregroundStyle(Palette.textMuted.color)
            ForEach(tracker.winkPeaks.displayedValues, id: \.name) { item in
                HStack {
                    Text(item.name)
                    Spacer()
                    Text(String(format: "%.2f", item.value))
                        .monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
            Button("Reset Peaks") {
                tracker.resetWinkPeaks()
            }
            .frame(minHeight: 44)
        }
    }

    private var blendShapesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Live Blend Shapes")
                .font(.headline)
            Text("Values run 0 to 1. The rest number is the resting baseline the detector measures against.")
                .font(.footnote)
                .foregroundStyle(Palette.textMuted.color)
            ForEach(tracker.reading.displayedValues, id: \.name) { item in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(item.name)
                        Spacer()
                        if let baseline = tracker.baselines[item.name] {
                            Text("rest \(String(format: "%.2f", baseline))")
                                .font(.caption)
                                .foregroundStyle(Palette.textMuted.color)
                        }
                        Text(String(format: "%.2f", item.value))
                            .monospacedDigit()
                    }
                    ProgressView(value: Double(item.value))
                        .accessibilityLabel("\(item.name), \(String(format: "%.2f", item.value))")
                }
            }
        }
    }

    private var controlsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Controls")
                .font(.headline)
            Button("Reset Baseline") {
                tracker.resetBaselines()
            }
            .frame(minHeight: 44)
            Button(isPaused ? "Resume Tracking" : "Pause Tracking") {
                if isPaused {
                    tracker.start()
                } else {
                    tracker.stop()
                }
                isPaused.toggle()
            }
            .frame(minHeight: 44)
        }
    }

    private var privacyNote: some View {
        Text("Face data stays on this device. Nothing is recorded or sent anywhere.")
            .font(.footnote)
            .foregroundStyle(Palette.textMuted.color)
    }
}
