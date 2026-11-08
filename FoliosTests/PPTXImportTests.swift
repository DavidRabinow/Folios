import XCTest
@testable import Folios

final class PPTXImportTests: XCTestCase {
    func testImportBioCapInvestorPitch() throws {
        let url = URL(fileURLWithPath: "/Users/davidrabinow/Downloads/BioCap_Investor_Pitch_Profit_Updated (1) (4).pptx")
        try XCTSkipIf(!FileManager.default.fileExists(atPath: url.path), "BioCap pptx not on disk")

        let deck = try PPTXImporter.importDeck(from: url)
        XCTAssertGreaterThanOrEqual(deck.slides.count, 10)
        XCTAssertFalse(deck.title.isEmpty)

        // Title slide should include BioCap branding text and at least one image.
        let titleTexts = deck.slides[0].elements.filter { $0.kind == .text }.map(\.text).joined(separator: " ")
        XCTAssertTrue(titleTexts.contains("BioCap"), "title texts: \(titleTexts)")
        XCTAssertTrue(deck.slides[0].elements.contains(where: { $0.kind == .image }))

        // Profit slide with donut chart image + $30 callouts.
        let profit = deck.slides.first { slide in
            slide.elements.contains { $0.kind == .text && $0.text.contains("Inside a $30 sale") }
        }
        XCTAssertNotNil(profit)
        XCTAssertTrue(profit!.elements.contains(where: { $0.kind == .image }))
        XCTAssertTrue(profit!.elements.contains(where: { $0.kind == .text && $0.text.contains("$30") }))
        XCTAssertTrue(profit!.elements.contains(where: { $0.kind == .text && $0.text.contains("86.0%") }))
    }

    func testImportBioCapTAM() throws {
        let url = URL(fileURLWithPath: "/Users/davidrabinow/Downloads/BioCap_VC_Opening_and_TAM (3) (2).pptx")
        try XCTSkipIf(!FileManager.default.fileExists(atPath: url.path), "TAM pptx not on disk")
        let deck = try PPTXImporter.importDeck(from: url)
        XCTAssertGreaterThanOrEqual(deck.slides.count, 3)
        XCTAssertTrue(deck.slides.contains { !$0.elements.isEmpty })
    }
}
