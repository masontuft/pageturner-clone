import Foundation
import PDFKit

/// The reader's state: which document is open and which page it is on. Views
/// render this and never keep their own page number.
final class ReaderModel: ObservableObject {

    @Published private(set) var document: PDFDocument?
    @Published private(set) var pageIndex: Int = 0
    @Published var errorMessage: String?

    private let store: DocumentStore

    init(store: DocumentStore = DocumentStore()) {
        self.store = store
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
