import SwiftUI

/// The guided wink calibration. It walks through a rest and six winks, shows
/// what it measured, and changes the two sliders only when the person says so.
struct WinkCalibrationView: View {
    @StateObject private var model: WinkCalibrationModel
    let tracker: FaceTracker

    @Environment(\.dismiss) private var dismiss

    init(tracker: FaceTracker) {
        self.tracker = tracker
        _model = StateObject(wrappedValue: WinkCalibrationModel(tracker: tracker))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.large) {
                if case .finished = model.snapshot.phase, let result = model.snapshot.result {
                    resultContent(result)
                } else {
                    stepContent
                }
            }
            .frame(maxWidth: 560)
            .padding(Spacing.large)
            .frame(maxWidth: .infinity)
        }
        .background(Palette.background.color)
        .foregroundStyle(Palette.text.color)
        .navigationTitle("Calibrate Winks")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Steps

    private var stepContent: some View {
        VStack(spacing: Spacing.large) {
            Text(title)
                .font(.largeTitle.weight(.semibold))
                .multilineTextAlignment(.center)
            Text(instruction)
                .font(.title3)
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.textMuted.color)

            progressDots

            if !model.snapshot.isFaceVisible {
                Label("No face in frame. Move into view of the front camera.", systemImage: "face.dashed")
                    .multilineTextAlignment(.center)
            } else if let note = model.snapshot.note {
                Text(message(for: note))
                    .multilineTextAlignment(.center)
                    .padding(Spacing.medium)
                    .background(
                        RoundedRectangle(cornerRadius: CornerRadius.control)
                            .fill(Palette.surface.color)
                    )
            }

#if targetEnvironment(simulator)
            Button("Play Simulated Calibration") {
                Task { await tracker.play(frames: SimulatedCalibration.frames) }
            }
            .frame(minHeight: 44)
#endif
        }
        .accessibilityElement(children: .contain)
    }

    private var progressDots: some View {
        HStack(spacing: Spacing.small) {
            ForEach(0..<model.snapshot.totalWinks, id: \.self) { (index: Int) in
                Circle()
                    .fill(index < model.snapshot.completedWinks ? Palette.brand.color : Palette.surface.color)
                    .overlay(Circle().stroke(Palette.border.color, lineWidth: 1))
                    .frame(width: 16, height: 16)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(model.snapshot.completedWinks) of \(model.snapshot.totalWinks) winks recorded")
    }

    private var title: String {
        switch model.snapshot.phase {
        case .resting:
            return "Get Ready"
        case .winking(let step):
            return step.eye == .right ? "Wink Your Right Eye" : "Wink Your Left Eye"
        case .finished:
            return "Done"
        }
    }

    private var instruction: String {
        switch model.snapshot.phase {
        case .resting:
            return "Sit where you read. Relax your face, look at the screen, and hold still for a moment."
        case .winking(let step):
            let perEye: Int = model.snapshot.totalWinks / 2
            return "Wink \(step.number) of \(perEye). Close one eye firmly, then open it."
        case .finished:
            return ""
        }
    }

    private func message(for note: WinkCalibrator.Note) -> String {
        switch note {
        case .holdStill:
            return "Hold still while your resting face is measured."
        case .blink:
            return "That looked like a blink. Close only one eye."
        case .wrongEye:
            return "That was the other eye. Wink the eye named above."
        case .tooWeak:
            return "That wink was too light. Close the eye a little more firmly."
        case .tooBrief:
            return "That was too quick to measure. Try again."
        case .heldTooLong:
            return "Open the eye again, then wink for less than a second."
        }
    }

    // MARK: - Result

    private func resultContent(_ result: WinkCalibrator.Result) -> some View {
        VStack(spacing: Spacing.large) {
            Text("Your Settings")
                .font(.largeTitle.weight(.semibold))
            VStack(alignment: .leading, spacing: Spacing.small) {
                Text("Hold time: \(result.holdSeconds.formatted(.number.precision(.fractionLength(2)))) seconds")
                Text("Movement sensitivity: \(percent(result.sensitivity)) percent")
                Text("Hold time sensitivity: \(percent(result.durationSensitivity)) percent")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Spacing.medium)
            .background(
                RoundedRectangle(cornerRadius: CornerRadius.card)
                    .fill(Palette.surface.color)
            )

            if result.didFit && result.warnings.isEmpty
                && result.sensitivity == GestureSensitivity.standard
                && result.durationSensitivity == GestureSensitivity.standard {
                Text("Your winks already clear the standard settings, so nothing needs to change.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Palette.textMuted.color)
            }

            ForEach(result.warnings, id: \.self) { (warning: WinkCalibrator.Warning) in
                Text(message(for: warning))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Palette.textMuted.color)
            }

            Button {
                model.apply()
                dismiss()
            } label: {
                Text("Use These Settings")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .tint(Palette.brand.color)
            .foregroundStyle(Palette.onBrand.color)

            Button("Try Again") {
                model.restart()
            }
            .frame(minHeight: 44)
        }
    }

    private func message(for warning: WinkCalibrator.Warning) -> String {
        switch warning {
        case .winksAreWeak:
            return "Your winks are light, so movement sensitivity is as high as it goes."
        case .winksAreShort:
            return "Some winks were shorter than the shortest hold time."
        case .couldNotFit:
            return "No setting caught every wink. These are the closest. Try again with firmer, longer winks."
        }
    }

    private func percent(_ value: Float) -> Int {
        Int((value * 100).rounded())
    }
}
