import PDFKit
import SwiftUI

/// PDFKit's PDFView, wrapped for SwiftUI. It shows whatever page it is told
/// to and holds no state of its own, like a controlled input in React.
struct PDFPageView: UIViewRepresentable {
    let document: PDFDocument
    let pageIndex: Int
    let pagesPerScreen: Int

    func makeUIView(context: Context) -> PDFView {
        let view: PDFView = PDFView()
        view.displaysAsBook = false
        // No gaps around the page, so the notes are as large as they can be.
        view.displaysPageBreaks = false
        view.pageBreakMargins = .zero
        view.interpolationQuality = .high
        view.backgroundColor = UIColor(Palette.surface.color)
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        if view.document !== document {
            view.document = document
        }
        let mode: PDFDisplayMode = pagesPerScreen == 2 ? .twoUp : .singlePage
        if view.displayMode != mode {
            view.displayMode = mode
        }
        view.autoScales = true
        let firstIndex: Int = ReaderLayout.firstPageIndex(showing: pageIndex, pagesPerScreen: pagesPerScreen)
        if let page = document.page(at: firstIndex) {
            view.go(to: page)
        }
    }
}
