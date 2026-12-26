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
    /// Where iOS puts a copy of a file shared to the app.
    let inbox: URL
    let defaults: UserDefaults

    init(
        directory: URL = URL.applicationSupportDirectory.appending(path: "Reader"),
        inbox: URL = URL.documentsDirectory.appending(path: "Inbox"),
        defaults: UserDefaults = .standard
    ) {
        self.directory = directory
        self.inbox = inbox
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
            removeIfInInbox(source)
        }

        let data: Data = try Data(contentsOf: source)
        guard let document = PDFDocument(data: data), !document.isLocked, document.pageCount > 0 else {
            throw DocumentStoreError.notAReadablePDF
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        keepOutOfBackups()
        try data.write(to: copyURL, options: .atomic)
        defaults.set(source.deletingPathExtension().lastPathComponent, forKey: Self.nameKey)
        lastPageIndex = 0
        return document
    }

    /// Leave the reader's folder out of iCloud and computer backups, so sheet
    /// music stays on this device, as the privacy policy says. Does nothing
    /// before the folder exists.
    func keepOutOfBackups() {
        var folder: URL = directory
        var values: URLResourceValues = URLResourceValues()
        values.isExcludedFromBackup = true
        try? folder.setResourceValues(values)
    }

    /// The share sheet leaves its own copy in the inbox. The app has read it by
    /// now, so remove it. Files anywhere else belong to the person and are
    /// never touched.
    private func removeIfInInbox(_ source: URL) {
        let folder: URL = source.deletingLastPathComponent().resolvingSymlinksInPath()
        guard folder.path == inbox.resolvingSymlinksInPath().path else { return }
        try? FileManager.default.removeItem(at: source)
    }
}
