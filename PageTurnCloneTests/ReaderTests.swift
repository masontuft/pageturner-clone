import PDFKit
import XCTest
@testable import PageTurnClone

/// Page arithmetic, and keeping the last document and page.
final class ReaderTests: XCTestCase {

    private var folder: URL = URL.temporaryDirectory
    private var suiteName: String = ""

    override func setUpWithError() throws {
        suiteName = "ReaderTests-\(UUID().uuidString)"
        folder = URL.temporaryDirectory.appending(path: suiteName)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        UserDefaults.standard.removePersistentDomain(forName: suiteName)
        try FileManager.default.removeItem(at: folder)
    }

    private func makeStore() throws -> DocumentStore {
        let defaults: UserDefaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        return DocumentStore(directory: folder.appending(path: "Reader"), defaults: defaults)
    }

    private func makePDF(named name: String, pages: Int) throws -> URL {
        let url: URL = folder.appending(path: "\(name).pdf")
        let renderer: UIGraphicsPDFRenderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792))
        try renderer.writePDF(to: url) { context in
            for _ in 0..<pages {
                context.beginPage()
            }
        }
        return url
    }

    func testPortraitShowsOnePageAndLandscapeTwo() {
        XCTAssertEqual(ReaderLayout.pagesPerScreen(for: CGSize(width: 800, height: 1100)), 1)
        XCTAssertEqual(ReaderLayout.pagesPerScreen(for: CGSize(width: 1100, height: 800)), 2)
    }

    func testTurnsMoveByWhatIsOnScreenAndStopAtTheEnds() {
        XCTAssertEqual(ReaderLayout.nextPageIndex(from: 0, pagesPerScreen: 1, pageCount: 5), 1)
        XCTAssertEqual(ReaderLayout.nextPageIndex(from: 1, pagesPerScreen: 2, pageCount: 5), 2)
        XCTAssertEqual(ReaderLayout.nextPageIndex(from: 4, pagesPerScreen: 2, pageCount: 5), 4)
        XCTAssertEqual(ReaderLayout.previousPageIndex(from: 3, pagesPerScreen: 2), 0)
        XCTAssertEqual(ReaderLayout.previousPageIndex(from: 0, pagesPerScreen: 1), 0)
    }

    func testPageLabelHandlesASingleLastPage() {
        XCTAssertEqual(ReaderLayout.pageLabel(pageIndex: 2, pagesPerScreen: 2, pageCount: 5), "Pages 3 to 4 of 5")
        XCTAssertEqual(ReaderLayout.pageLabel(pageIndex: 4, pagesPerScreen: 2, pageCount: 5), "Page 5 of 5")
    }

    func testReopensTheLastDocumentOnTheLastPage() throws {
        let model: ReaderModel = ReaderModel(store: try makeStore())
        model.open(try makePDF(named: "Sonata", pages: 4))
        model.turnForward(pagesPerScreen: 1)
        model.turnForward(pagesPerScreen: 1)

        let reopened: ReaderModel = ReaderModel(store: try makeStore())
        XCTAssertEqual(reopened.documentName, "Sonata")
        XCTAssertEqual(reopened.pageCount, 4)
        XCTAssertEqual(reopened.pageIndex, 2)
    }

    func testABadFileKeepsTheDocumentAlreadyOpen() throws {
        let model: ReaderModel = ReaderModel(store: try makeStore())
        model.open(try makePDF(named: "Sonata", pages: 4))
        let badFile: URL = folder.appending(path: "notes.pdf")
        try Data("not a pdf".utf8).write(to: badFile)

        model.open(badFile)

        XCTAssertNotNil(model.errorMessage)
        XCTAssertEqual(model.documentName, "Sonata")
        XCTAssertEqual(ReaderModel(store: try makeStore()).pageCount, 4)
    }

    /// The glass panel must stay readable over the darkest and lightest page.
    func testGlassPanelTextKeepsContrastOverAnyPage() {
        func luminance(_ channels: [Double]) -> Double {
            let linear: [Double] = channels.map { (value: Double) -> Double in
                value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
        }
        func channels(_ hex: UInt32) -> [Double] {
            [16, 8, 0].map { (shift: UInt32) -> Double in Double((hex >> shift) & 0xFF) / 255.0 }
        }
        let pairs: [(UInt32, UInt32)] = [
            (Palette.text.lightHex, Palette.surface.lightHex),
            (Palette.text.darkHex, Palette.surface.darkHex),
        ]
        for (text, surface) in pairs {
            for pageBehind in [0.0, 1.0] {
                let blended: [Double] = channels(surface).map { (value: Double) -> Double in
                    value * GlassPanel.fillOpacity + pageBehind * (1 - GlassPanel.fillOpacity)
                }
                let values: [Double] = [luminance(channels(text)), luminance(blended)].sorted()
                XCTAssertGreaterThanOrEqual((values[1] + 0.05) / (values[0] + 0.05), 4.5)
            }
        }
    }
}
