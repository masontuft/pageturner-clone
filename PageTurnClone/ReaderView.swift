import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// The main screen: first-launch setup, then the open PDF or an invitation to
/// choose one.
///
/// A wink or mouth shift turns the page. So does a swipe, or a tap on the left
/// or right edge. A tap in the middle shows or hides the controls.
struct ReaderView: View {
    @StateObject private var model: ReaderModel = ReaderModel()
    @StateObject private var faceInput: ReaderFaceInput = ReaderFaceInput()
    @AppStorage("hasCompletedSetup") private var hasCompletedSetup: Bool = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var isChoosingFile: Bool = false
    @State private var isShowingSettings: Bool = false
    @State private var isTestingFace: Bool = false
    @State private var isShowingControls: Bool = true

    var body: some View {
        Group {
            if !hasCompletedSetup {
                SetupView(faceInput: faceInput) {
                    hasCompletedSetup = true
                }
            } else if model.document != nil {
                openDocument
            } else {
                emptyState
            }
        }
        .background(Palette.background.color)
        .fileImporter(isPresented: $isChoosingFile, allowedContentTypes: [.pdf]) { (result: Result<URL, Error>) in
            switch result {
            case .success(let url):
                open(url)
            case .failure:
                model.reportPickerFailure()
            }
        }
        // A PDF sent here from the share sheet or opened from Files.
        .onOpenURL { (url: URL) in
            isShowingSettings = false
            open(url)
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsView(
                tracker: faceInput.tracker,
                faceInput: faceInput,
                onGuidanceAction: perform
            ) { (isTesting: Bool) in
                isTestingFace = isTesting
            }
        }
        .onAppear { updateCamera() }
        .onChange(of: scenePhase) { updateCamera() }
        .onChange(of: hasCompletedSetup) { updateCamera() }
        .onChange(of: model.document != nil) { updateCamera() }
        .onChange(of: isTestingFace) { updateCamera() }
        .alert(
            "Could Not Open the File",
            isPresented: Binding(
                get: { model.errorMessage != nil },
                set: { (isPresented: Bool) in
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

    private func open(_ url: URL) {
        model.open(url)
        isShowingControls = true
    }

    @ViewBuilder
    private var openDocument: some View {
        if let document = model.document {
            GeometryReader { (geometry: GeometryProxy) in
                let pagesPerScreen: Int = ReaderLayout.pagesPerScreen(for: geometry.size)
                ZStack(alignment: .bottom) {
                    PDFPageView(document: document, pageIndex: model.pageIndex, pagesPerScreen: pagesPerScreen)
                    touchLayer(width: geometry.size.width, pagesPerScreen: pagesPerScreen)
                    messages(maximumHeight: geometry.size.height * 0.4)
                    if isShowingControls {
                        controls(pagesPerScreen: pagesPerScreen)
                    }
                }
                .onReceive(faceInput.tracker.gestures) { (gesture: PageTurnGesture) in
                    turnByFace(gesture, pagesPerScreen: pagesPerScreen)
                }
            }
            // The screen must not dim or lock in the middle of a piece.
            .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        }
    }

    // MARK: - Camera

    private func updateCamera() {
        faceInput.refreshCameraAccess()
        let hasUse: Bool = ReaderFaceInput.shouldRunCamera(
            hasDocument: hasCompletedSetup && model.document != nil,
            isTestingFace: isTestingFace,
            isInBackground: scenePhase == .background
        )
        faceInput.setCameraRunning(hasUse && faceInput.cameraAccess == .allowed)
        // Setup normally asks first. This covers a permission reset since then.
        if hasUse && faceInput.cameraAccess == .notAsked {
            Task {
                await faceInput.requestCameraIfNeeded()
                if faceInput.cameraAccess != .notAsked {
                    updateCamera()
                }
            }
        }
    }

    private func perform(_ action: FaceGuidance.Action) {
        switch action {
        case .openSettings:
            if let url: URL = URL(string: UIApplication.openSettingsURLString) {
                openURL(url)
            }
        case .tryAgain:
            updateCamera()
        }
    }

    // MARK: - Page turns

    /// Turn for a face gesture, unless something is covering the music. Every
    /// gesture gets a message, even at the last page.
    private func turnByFace(_ gesture: PageTurnGesture, pagesPerScreen: Int) {
        guard !isShowingSettings, !isChoosingFile else { return }
        faceInput.showCue(model.turn(gesture, pagesPerScreen: pagesPerScreen))
    }

    /// Turn for a tap or swipe. The page changing is the feedback, so a message
    /// appears only when it cannot change.
    private func turnByHand(_ gesture: PageTurnGesture, pagesPerScreen: Int) {
        let cue: TurnCue = model.turn(gesture, pagesPerScreen: pagesPerScreen)
        if cue.isAtEnd {
            faceInput.showCue(cue)
        }
    }

    /// Three invisible tap areas, with one swipe gesture across all of them.
    /// These are tap gestures, not Buttons, because a Button also fires when a
    /// swipe ends inside it, and that would turn two pages.
    private func touchLayer(width: CGFloat, pagesPerScreen: Int) -> some View {
        HStack(spacing: 0) {
            tapZone("Previous Page") {
                turnByHand(.previousPage, pagesPerScreen: pagesPerScreen)
            }
            .frame(width: width * 0.25)
            tapZone("Show or Hide Controls") {
                isShowingControls.toggle()
            }
            tapZone("Next Page") {
                turnByHand(.nextPage, pagesPerScreen: pagesPerScreen)
            }
            .frame(width: width * 0.25)
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: ReaderLayout.minimumSwipeDistance)
                .onEnded { (drag: DragGesture.Value) in
                    if let gesture: PageTurnGesture = ReaderLayout.swipeTurn(for: drag.translation) {
                        turnByHand(gesture, pagesPerScreen: pagesPerScreen)
                    }
                }
        )
    }

    private func tapZone(_ label: String, action: @escaping () -> Void) -> some View {
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture(perform: action)
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, action)
    }

    // MARK: - Messages

    /// The only things drawn over the music while playing: why gestures are not
    /// working, and what the last page turn did.
    private func messages(maximumHeight: CGFloat) -> some View {
        VStack(spacing: Spacing.small) {
            if let cue: TurnCue = faceInput.turnCue {
                Label(cue.title, systemImage: cue.symbol)
                    .font(.headline)
                    .padding(.horizontal, Spacing.medium)
                    .padding(.vertical, Spacing.small)
                    .modifier(StatusPanel())
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
            if let guidance: FaceGuidance = faceInput.guidance,
               isShowingControls || guidance.staysWhenControlsAreHidden {
                // Falls back to one line where large text leaves no room.
                ViewThatFits(in: .vertical) {
                    if isShowingControls {
                        GuidanceBanner(guidance: guidance, isCompact: false, onAction: perform)
                    }
                    GuidanceBanner(guidance: guidance, isCompact: true, onAction: perform)
                }
                .frame(maxHeight: maximumHeight, alignment: .top)
                .allowsHitTesting(isShowingControls)
            }
            Spacer(minLength: 0)
        }
        .padding(Spacing.medium)
        .animation(.easeOut(duration: 0.15), value: faceInput.turnCue)
    }

#if targetEnvironment(simulator)
    /// Stand-ins for the camera, so page turns can be tried in the simulator.
    private var simulatorButtons: some View {
        HStack(spacing: Spacing.medium) {
            ForEach([SimulatedGesture.winkLeft, .blink, .winkRight], id: \.self) { (gesture: SimulatedGesture) in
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

    // MARK: - Controls

    /// A slim bar, so the controls cover as little music as possible. It falls
    /// back to more rows when one will not fit, on a narrow screen or with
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
                    HStack(spacing: Spacing.small) {
                        documentButtons
                    }
                    .fixedSize()
                }
                VStack(spacing: Spacing.small) {
                    documentSummary(pagesPerScreen: pagesPerScreen)
                    HStack(spacing: Spacing.small) {
                        documentButtons
                    }
                    .fixedSize()
                }
                VStack(spacing: Spacing.small) {
                    pageLabel(pagesPerScreen: pagesPerScreen)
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
            pageLabel(pagesPerScreen: pagesPerScreen)
                .fixedSize()
        }
    }

    private func pageLabel(pagesPerScreen: Int) -> some View {
        Text(ReaderLayout.pageLabel(
            pageIndex: model.pageIndex,
            pagesPerScreen: pagesPerScreen,
            pageCount: model.pageCount
        ))
        .font(.subheadline)
        .monospacedDigit()
    }

    @ViewBuilder
    private var documentButtons: some View {
        Button("Choose a PDF") { isChoosingFile = true }
            .buttonStyle(FilledButtonStyle())
        Button("Settings") { isShowingSettings = true }
            .buttonStyle(FilledButtonStyle())
    }

    // MARK: - No document yet

    /// Centered when it fits, and scrolls when large text or a short screen
    /// leaves no room.
    private var emptyState: some View {
        GeometryReader { (geometry: GeometryProxy) in
            ScrollView {
                VStack(spacing: Spacing.large) {
                    Text("Open Your Sheet Music")
                        .font(.title)
                        .accessibilityAddTraits(.isHeader)
                    Text("Choose a PDF from Files or iCloud Drive, or share one to Face Page Turner from another app. The app keeps a copy on this device and returns to your page next time.")
                        .foregroundStyle(Palette.textMuted.color)
                    Button("Choose a PDF") { isChoosingFile = true }
                        .buttonStyle(FilledButtonStyle())
                    Button("Settings") { isShowingSettings = true }
                        .frame(minWidth: 44, minHeight: 44)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: 560)
                .padding(Spacing.extraLarge)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
        }
        .foregroundStyle(Palette.text.color)
        .tint(Palette.text.color)
    }
}

/// The main action style: dark text on the brand fill, at least 44 points tall.
struct FilledButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(Palette.onBrand.color)
            .padding(.horizontal, Spacing.large)
            .padding(.vertical, Spacing.small)
            .frame(minHeight: 44)
            .background(Palette.brand.color, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1.0)
    }
}

/// A floating glass panel for controls. It turns solid when the user asks for
/// reduced transparency or increased contrast.
struct GlassPanel: ViewModifier {
    /// High enough that text stays readable over black notes or white paper.
    static let fillOpacity: Double = 0.9

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape: RoundedRectangle = RoundedRectangle(cornerRadius: CornerRadius.card)
        content
            .background {
                if reduceTransparency || contrast == .increased {
                    shape.fill(Palette.surface.color)
                } else {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(Palette.surface.color.opacity(Self.fillOpacity))
                }
            }
            .overlay(shape.stroke(Palette.border.color, lineWidth: 1))
    }
}
