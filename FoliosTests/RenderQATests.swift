import XCTest
@testable import Folios
import AppKit

final class RenderQATests: XCTestCase {
    func testExportBioCapPreviewPNGs() throws {
        let url = URL(fileURLWithPath: "/Users/davidrabinow/Downloads/BioCap_Investor_Pitch_Profit_Updated (1) (4).pptx")
        try XCTSkipIf(!FileManager.default.fileExists(atPath: url.path))
        let deck = try PPTXImporter.importDeck(from: url)
        let out = URL(fileURLWithPath: "/tmp/folios-qa")
        try? FileManager.default.removeItem(at: out)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

        let indices = [0, min(12, deck.slides.count-1)]
        // also find $30 slide
        var targets = Set(indices)
        if let idx = deck.slides.firstIndex(where: { $0.elements.contains { $0.text.contains("Inside a $30 sale") } }) {
            targets.insert(idx)
        }
        targets.insert(1); targets.insert(2)
        for i in targets.sorted() where i < deck.slides.count {
            let image = SlideRenderer.image(of: deck.slides[i], size: CGSize(width: 1280, height: 720))
            let tiff = image.tiffRepresentation!
            let rep = NSBitmapImageRep(data: tiff)!
            let png = rep.representation(using: .png, properties: [:])!
            let path = out.appendingPathComponent("slide-\(i+1).png")
            try png.write(to: path)
            print("WROTE \(path.path) elements=\(deck.slides[i].elements.count)")
        }
        // summary
        for (i, s) in deck.slides.enumerated() {
            let texts = s.elements.filter { $0.kind == .text }.map(\.text)
            let imgs = s.elements.filter { $0.kind == .image }.count
            print("slide\(i+1): elems=\(s.elements.count) imgs=\(imgs) texts=\(texts.prefix(3))")
        }
    }
}
