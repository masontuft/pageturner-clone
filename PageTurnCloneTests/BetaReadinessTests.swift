import XCTest
@testable import PageTurnClone

/// Settings outside the code that external TestFlight testing depends on.
final class BetaReadinessTests: XCTestCase {

    private func infoValue(_ key: String) throws -> Any {
        try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: key), "\(key) is missing from Info.plist")
    }

    func testCameraTextSaysWhatHappensToFaceData() throws {
        let text: String = try XCTUnwrap(try infoValue("NSCameraUsageDescription") as? String)
        XCTAssertTrue(text.contains("detect facial gestures"))
        XCTAssertTrue(text.contains("on your device"))
        XCTAssertTrue(text.contains("Nothing is recorded"))
    }

    func testPDFsCanBeSharedToTheApp() throws {
        let types: [[String: Any]] = try XCTUnwrap(try infoValue("CFBundleDocumentTypes") as? [[String: Any]])
        let contentTypes: [String] = types.flatMap { (type: [String: Any]) -> [String] in
            type["LSItemContentTypes"] as? [String] ?? []
        }
        XCTAssertTrue(contentTypes.contains("com.adobe.pdf"))
        // False means iOS hands over a copy, which DocumentStore then removes.
        XCTAssertEqual(try infoValue("LSSupportsOpeningDocumentsInPlace") as? Bool, false)
    }

    func testBuildNumberIsPastTheInternalBuilds() throws {
        let build: String = try XCTUnwrap(try infoValue("CFBundleVersion") as? String)
        XCTAssertGreaterThan(try XCTUnwrap(Int(build)), 6)
    }

    /// Builds 1 to 6 were uploaded as internal only, which is permanent.
    func testReleaseScriptUploadsForExternalTesters() throws {
        let script: URL = URL(filePath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appending(path: "scripts/release.sh")
        guard let text: String = try? String(contentsOf: script, encoding: .utf8) else {
            throw XCTSkip("The repo is not on this machine, as on a physical device.")
        }
        let words: String = text.split(whereSeparator: { (character: Character) -> Bool in
            character.isWhitespace
        }).joined()
        XCTAssertTrue(words.contains("<key>testFlightInternalTestingOnly</key><false/>"))
    }
}
