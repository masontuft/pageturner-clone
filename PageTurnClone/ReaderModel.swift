import Foundation
import PDFKit

/// What a page turn did, for the brief message on screen. A turn at either end
/// says so, so a gesture never looks like it was missed.
enum TurnCue: Equatable {
    case nextPage
    case previousPage
    case atLastPage
    case atFirstPage

    var title: String {
        switch self {
        case .nextPage:
            return "Next Page"
        case .previousPage:
            return "Previous Page"
        case .atLastPage:
            return "Already on the Last Page"
        case .atFirstPage:
            return "Already on the First Page"
        }
    }

    var symbol: String {
        switch self {
        case .nextPage:
            return "arrow.right"
        case .previousPage:
            return "arrow.left"
        case .atLastPage:
            return "arrow.right.to.line"
        case .atFirstPage:
            return "arrow.left.to.line"
        }
    }

    /// True when the page did not change.
    var isAtEnd: Bool {
        self == .atLastPage || self == .atFirstPage
    }
}

/// The reader's state: which document is open and which page it is on. Views
/// render this and never keep their own page number.
final class ReaderModel: ObservableObject {

    @Published private(set) var document: PDFDocument?
    @Published private(set) var pageIndex: Int = 0
    @Published var errorMessage: String?

    private let store: DocumentStore

    init(store: DocumentStore = DocumentStore()) {
        self.store = store
        // Covers a copy saved by a build that did not do this yet.
        store.keepOutOfBackups()
        if let savedDocument = store.lastDocument() {
            document = savedDocument
            pageIndex = min(max(store.lastPageIndex, 0), savedDocument.pageCount - 1)
        }
    }

    var documentName: String {
        store.lastDocumentName ?? ""
    }

    var pageCount: Int {
        document?.pageCount ?? 0
    }

    func open(_ url: URL) {
        do {
            document = try store.importDocument(from: url)
            pageIndex = 0
        } catch {
            errorMessage = "That file could not be opened. Choose a PDF without a password."
        }
    }

    /// Files could not hand over the file, for example an iCloud download that
    /// did not finish.
    func reportPickerFailure() {
        errorMessage = "Files could not provide that PDF. Check that it has downloaded, then try again."
    }

    /// Turn one screen and say what happened.
    @discardableResult
    func turn(_ gesture: PageTurnGesture, pagesPerScreen: Int) -> TurnCue {
        let pageBefore: Int = pageIndex
        switch gesture {
        case .nextPage:
            turnForward(pagesPerScreen: pagesPerScreen)
            return pageIndex == pageBefore ? .atLastPage : .nextPage
        case .previousPage:
            turnBack(pagesPerScreen: pagesPerScreen)
            return pageIndex == pageBefore ? .atFirstPage : .previousPage
        }
    }

    func turnForward(pagesPerScreen: Int) {
        move(to: ReaderLayout.nextPageIndex(from: pageIndex, pagesPerScreen: pagesPerScreen, pageCount: pageCount))
    }

    func turnBack(pagesPerScreen: Int) {
        move(to: ReaderLayout.previousPageIndex(from: pageIndex, pagesPerScreen: pagesPerScreen))
    }

    private func move(to newIndex: Int) {
        pageIndex = newIndex
        store.lastPageIndex = newIndex
    }
}
