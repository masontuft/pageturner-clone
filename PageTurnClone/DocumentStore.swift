import Foundation
import PDFKit

enum DocumentStoreError: Error {
    case notAReadablePDF
}

/// Keeps a private copy of the last PDF opened, plus the page the reader was
/// on. Nothing else is stored.
struct DocumentStore {

    private static let nameKey: String = "lastDocumentName"
    private static let pageKey: String = "lastPageIndex"

    let directory: URL
    let defaults: UserDefaults

    init(
        directory: URL = URL.applicationSupportDirectory.appending(path: "Reader"),
        defaults: UserDefaults = .standard
    ) {
        self.directory = directory
        self.defaults = defaults
    }

    private var copyURL: URL {
        directory.appending(path: "current.pdf")
    }

    var lastDocumentName: String? {
        defaults.string(forKey: Self.nameKey)
    }

    var lastPageIndex: Int {
        get { defaults.integer(forKey: Self.pageKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.pageKey) }
    }

    /// The saved copy, or nil when nothing has been opened yet.
    func lastDocument() -> PDFDocument? {
        guard lastDocumentName != nil else { return nil }
        return PDFDocument(url: copyURL)
    }

    /// Copy a PDF into the app. The old copy is replaced only after the new
    /// file is known to be readable, so a bad pick loses nothing.
    func importDocument(from source: URL) throws -> PDFDocument {
        // Files picked from outside the app need this before they can be read.
        let isScoped: Bool = source.startAccessingSecurityScopedResource()
        defer {
            if isScoped {
                source.stopAccessingSecurityScopedResource()
            }
        }

        let data: Data = try Data(contentsOf: source)
        guard let document = PDFDocument(data: data), !document.isLocked, document.pageCount > 0 else {
            throw DocumentStoreError.notAReadablePDF
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: copyURL, options: .atomic)
        defaults.set(source.deletingPathExtension().lastPathComponent, forKey: Self.nameKey)
        lastPageIndex = 0
        return document
    }
}
