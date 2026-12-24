import SwiftUI

/// A solid panel for messages. Glass is kept for the floating controls, so
/// anything meant to be read sits on this instead.
struct StatusPanel: ViewModifier {
    func body(content: Content) -> some View {
        let shape: RoundedRectangle = RoundedRectangle(cornerRadius: CornerRadius.card)
        content
            .foregroundStyle(Palette.text.color)
            .background(Palette.surface.color, in: shape)
            .overlay(shape.stroke(Palette.border.color, lineWidth: 1))
    }
}

/// Says why face gestures are not working and how to fix it. The compact form
/// is one line, for when the controls are hidden and the music comes first.
struct GuidanceBanner: View {
    let guidance: FaceGuidance
    let isCompact: Bool
    let onAction: (FaceGuidance.Action) -> Void

    var body: some View {
        if isCompact {
            title
                // Shrinks only when there is no room, so it is never cut off.
                .minimumScaleFactor(0.5)
                .padding(.horizontal, Spacing.medium)
                .padding(.vertical, Spacing.small)
                .modifier(StatusPanel())
        } else {
            VStack(alignment: .leading, spacing: Spacing.small) {
                title
                Text(guidance.detail)
                    .font(.body)
                if let action: FaceGuidance.Action = guidance.action {
                    GuidanceActionButton(action: action, onAction: onAction)
                }
            }
            .padding(Spacing.medium)
            .frame(maxWidth: 560, alignment: .leading)
            .modifier(StatusPanel())
        }
    }

    private var title: some View {
        Label(guidance.title, systemImage: guidance.symbol)
            .font(.headline)
    }
}

/// The one thing a person can do about a guidance message.
struct GuidanceActionButton: View {
    let action: FaceGuidance.Action
    let onAction: (FaceGuidance.Action) -> Void

    var body: some View {
        Button(action == .openSettings ? "Open Settings" : "Try Again") {
            onAction(action)
        }
        .buttonStyle(FilledButtonStyle())
    }
}
