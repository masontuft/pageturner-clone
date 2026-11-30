import SwiftUI
import UniformTypeIdentifiers

/// The main screen: the open PDF, or an invitation to choose one.
///
/// Tapping the left edge turns back, the right edge turns forward, and the
/// middle shows or hides the controls.
struct ReaderView: View {
    @StateObject private var model = ReaderModel()
    @State private var isChoosingFile = false
    @State private var isShowingFaceTest = false
    @State private var isShowingControls = true

    var body: some View {
        Group {
            if model.document != nil {
                openDocument
            } else {
                emptyState
            }
        }
        .background(Palette.background.color)
        .fileImporter(isPresented: $isChoosingFile, allowedContentTypes: [.pdf]) { result in
            if case .success(let url) = result {
                model.open(url)
                isShowingControls = true
            }
        }
        .sheet(isPresented: $isShowingFaceTest) {
            FaceTestView()
        }
        .alert(
            "Could Not Open the File",
            isPresented: Binding(
                get: { model.errorMessage != nil },
                set: { isPresented in
                    if !isPresented {
                        model.errorMessage = nil
                    }
                }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    @ViewBuilder
    private var openDocument: some View {
        if let document = model.document {
            GeometryReader { geometry in
                let pagesPerScreen: Int = ReaderLayout.pagesPerScreen(for: geometry.size)
                ZStack(alignment: .bottom) {
                    PDFPageView(document: document, pageIndex: model.pageIndex, pagesPerScreen: pagesPerScreen)
                    tapZones(width: geometry.size.width, pagesPerScreen: pagesPerScreen)
                    if isShowingControls {
                        controls(pagesPerScreen: pagesPerScreen)
                    }
                }
            }
            // The screen must not dim or lock in the middle of a piece.
            .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        }
    }

    private func tapZones(width: CGFloat, pagesPerScreen: Int) -> some View {
        HStack(spacing: 0) {
            tapZone("Previous Page") {
                model.turnBack(pagesPerScreen: pagesPerScreen)
            }
            .frame(width: width * 0.25)
            tapZone("Show or Hide Controls") {
                isShowingControls.toggle()
            }
            tapZone("Next Page") {
                model.turnForward(pagesPerScreen: pagesPerScreen)
            }
            .frame(width: width * 0.25)
        }
    }

    private func tapZone(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Color.clear
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func controls(pagesPerScreen: Int) -> some View {
        VStack(spacing: Spacing.small) {
            Text(model.documentName)
                .font(.headline)
                .lineLimit(1)
            Text(ReaderLayout.pageLabel(
                pageIndex: model.pageIndex,
                pagesPerScreen: pagesPerScreen,
                pageCount: model.pageCount
            ))
            .font(.subheadline)
            .monospacedDigit()
            HStack(spacing: Spacing.medium) {
                Button("Choose a PDF") { isChoosingFile = true }
                    .buttonStyle(FilledButtonStyle())
                Button("Face Test") { isShowingFaceTest = true }
                    .buttonStyle(FilledButtonStyle())
            }
        }
        .foregroundStyle(Palette.text.color)
        .padding(Spacing.medium)
        .modifier(GlassPanel())
        .padding(Spacing.medium)
    }

    private var emptyState: some View {
        VStack(spacing: Spacing.large) {
            Text("Open Your Sheet Music")
                .font(.title)
                .multilineTextAlignment(.center)
            Text("Choose a PDF from Files or iCloud Drive. The app keeps a copy and returns to your page next time.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.textMuted.color)
            Button("Choose a PDF") { isChoosingFile = true }
                .buttonStyle(FilledButtonStyle())
            Button("Face Test") { isShowingFaceTest = true }
                .frame(minHeight: 44)
        }
        .foregroundStyle(Palette.text.color)
        .tint(Palette.text.color)
        .padding(Spacing.extraLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The main action style: dark text on the brand fill, at least 44 points tall.
struct FilledButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Palette.onBrand.color)
            .padding(.horizontal, Spacing.large)
            .frame(minHeight: 44)
            .background(Palette.brand.color, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1.0)
    }
}

/// A floating glass panel for controls. It turns solid when the user asks for
/// reduced transparency.
struct GlassPanel: ViewModifier {
    /// High enough that text stays readable over black notes or white paper.
    static let fillOpacity: Double = 0.9

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape: RoundedRectangle = RoundedRectangle(cornerRadius: CornerRadius.card)
        content
            .background {
                if reduceTransparency {
                    shape.fill(Palette.surface.color)
                } else {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(Palette.surface.color.opacity(Self.fillOpacity))
                }
            }
            .overlay(shape.stroke(Palette.border.color, lineWidth: 1))
    }
}
