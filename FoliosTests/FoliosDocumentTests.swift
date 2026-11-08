import XCTest
@testable import Folios

final class FoliosDocumentTests: XCTestCase {
    func testSampleDeckRoundTrip() throws {
        let original = SampleDeck.fieldNotes()
        let data = try FoliosCodec.encode(original)
        let decoded = try FoliosCodec.decode(data)
        XCTAssertEqual(decoded.version, 1)
        XCTAssertEqual(decoded.title, "Field Notes")
        XCTAssertEqual(decoded.slides.count, 5)
        XCTAssertEqual(decoded.slides[0].elements.count, original.slides[0].elements.count)
        XCTAssertTrue(decoded.slides[0].elements.contains(where: { $0.kind == .image }))
    }

    func testBundledFieldNotesResource() throws {
        let url = Bundle.main.url(forResource: "FieldNotes", withExtension: "folios")
            ?? Bundle(for: FoliosDocumentTests.self).url(forResource: "FieldNotes", withExtension: "folios")
        // Resource lives on the app target; fall back to sample path during source tests.
        let data: Data
        if let url {
            data = try Data(contentsOf: url)
        } else {
            let path = URL(fileURLWithPath: #file)
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("sample/FieldNotes.folios")
            data = try Data(contentsOf: path)
        }
        let deck = try FoliosCodec.decode(data)
        XCTAssertEqual(deck.slides.count, 5)
        XCTAssertEqual(deck.title, "Field Notes")
    }

    func testRejectsBadVersion() {
        let bad = FoliosDeck(version: 99, title: "Nope", slides: [.blank()])
        XCTAssertThrowsError(try FoliosCodec.normalize(bad))
    }

    func testZoomTransformFitProducesPositiveSize() {
        let available = CGSize(width: 1000, height: 600)
        let aspect = FoliosConstants.width / FoliosConstants.height
        let size: CGSize = {
            if available.width / available.height > aspect {
                return CGSize(width: available.height * aspect, height: available.height)
            }
            return CGSize(width: available.width, height: available.width / aspect)
        }()
        XCTAssertGreaterThan(size.width, 0)
        XCTAssertEqual(size.width / size.height, aspect, accuracy: 0.001)
    }

    func testImageValidationAcceptsFieldArt() {
        XCTAssertTrue(FoliosCodec.isAllowedImage(FieldNotesArtwork.dataURL))
        XCTAssertFalse(FoliosCodec.isAllowedImage("http://example.com/x.png"))
    }
}
