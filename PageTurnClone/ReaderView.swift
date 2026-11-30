import SwiftUI
import UniformTypeIdentifiers

/// The main screen: the open PDF, or an invitation to choose one.
///
/// A wink or mouth shift turns the page. Tapping the left edge turns back,
/// the right edge turns forward, and the middle shows or hides the controls.
struct ReaderView: View {
    @StateObject private var model = ReaderModel()
    @StateObject private var faceInput = ReaderFaceInput()
    @Environment(\.scenePhase) private var scenePhase
    @State private var isChoosingFile = false
    @State private var isShowingSettings = false
    @State private var isTestingFace = false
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
        .sheet(isPresented: $isShowingSettings) {
            SettingsView(tracker: faceInput.tracker) { isTesting in
                isTestingFace = isTesting
            }
        }
        .onAppear { updateCamera() }
        .onChange(of: scenePhase) { updateCamera() }
        .onChange(of: model.document != nil) { updateCamera() }
        .onChange(of: isTestingFace) { updateCamera() }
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
                    cues
                    if isShowingControls {
                        controls(pagesPerScreen: pagesPerScreen)
                    }
                }
                .onReceive(faceInput.tracker.gestures) { gesture in
                    turn(gesture, pagesPerScreen: pagesPerScreen)
                }
            }
            // The screen must not dim or lock in the middle of a piece.
            .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        }
    }

    private func updateCamera() {
        faceInput.setCameraRunning(ReaderFaceInput.shouldRunCamera(
            hasDocument: model.document != nil,
            isTestingFace: isTestingFace,
            isInBackground: scenePhase == .background
        ))
    }

    /// Turn for a face gesture, unless something is covering the music.
    private func turn(_ gesture: PageTurnGesture, pagesPerScreen: Int) {
        guard !isShowingSettings, !isChoosingFile else { return }
        let pageBefore: Int = model.pageIndex
        switch gesture {
        case .nextPage:
            model.turnForward(pagesPerScreen: pagesPerScreen)
        case .previousPage:
            model.turnBack(pagesPerScreen: pagesPerScreen)
        }
        if model.pageIndex != pageBefore {
            faceInput.showCue(for: gesture)
        }
    }

    /// The only things drawn over the music while playing.
    private var cues: some View {
        VStack(spacing: Spacing.small) {
            if faceInput.isFaceLost && isFaceTrackingAvailable {
                cue("Face Not Detected", symbol: "eye.slash")
            }
            if let gesture = faceInput.turnCue {
                cue(
                    gesture == .nextPage ? "Next Page" : "Previous Page",
                    symbol: gesture == .nextPage ? "arrow.right" : "arrow.left"
                )
                .transition(.opacity)
            }
            Spacer()
        }
        .padding(Spacing.medium)
        .animation(.easeOut(duration: 0.15), value: faceInput.turnCue)
        .allowsHitTesting(false)
    }

    private func cue(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .font(.headline)
            .foregroundStyle(Palette.text.color)
            .padding(.horizontal, Spacing.medium)
            .padding(.vertical, Spacing.small)
            .modifier(GlassPanel())
    }

    private var isFaceTrackingAvailable: Bool {
#if targetEnvironment(simulator)
        return true
#else
        return faceInput.tracker.isSupported
#endif
    }

#if targetEnvironment(simulator)
    /// Stand-ins for the camera, so page turns can be tried in the simulator.
    private var simulatorButtons: some View {
        HStack(spacing: Spacing.medium) {
            ForEach([SimulatedGesture.winkLeft, .blink, .winkRight], id: \.self) { gesture in
                Button(gesture.title) {
                    Task {
                        await faceInput.tracker.play(gesture)
                    }
                }
                .frame(minWidth: 44, minHeight: 44)
            }
        }
        .tint(Palette.text.color)
    }
#endif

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

    /// A slim bar, so the controls cover as little music as possible. It falls
    /// back to two rows when one will not fit, on a narrow screen or with
    /// large Dynamic Type.
    private func controls(pagesPerScreen: Int) -> some View {
        VStack(spacing: Spacing.small) {
#if targetEnvironment(simulator)
            simulatorButtons
                .padding(.horizontal, Spacing.medium)
                .modifier(GlassPanel())
#endif
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.large) {
                    documentSummary(pagesPerScreen: pagesPerScreen)
                    documentButtons
                }
                VStack(spacing: Spacing.small) {
                    documentSummary(pagesPerScreen: pagesPerScreen)
                    documentButtons
                }
            }
            .padding(.horizontal, Spacing.medium)
            .padding(.vertical, Spacing.small)
            .modifier(GlassPanel())
        }
        .foregroundStyle(Palette.text.color)
        .padding(Spacing.small)
    }

    private func documentSummary(pagesPerScreen: Int) -> some View {
        HStack(spacing: Spacing.medium) {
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
            .fixedSize()
        }
    }

    private var documentButtons: some View {
        HStack(spacing: Spacing.small) {
            Button("Choose a PDF") { isChoosingFile = true }
                .buttonStyle(FilledButtonStyle())
            Button("Settings") { isShowingSettings = true }
                .buttonStyle(FilledButtonStyle())
        }
        .fixedSize()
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
            Button("Settings") { isShowingSettings = true }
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
