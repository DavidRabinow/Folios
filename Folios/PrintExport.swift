import AppKit
import PDFKit

enum PrintExport {
    /// Offline print: render deck to a temporary PDF (skipping blank slides), then open the macOS print panel.
    static func printDeck(_ deck: FoliosDeck, title: String) throws {
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent("folios-print-\(UUID().uuidString).pdf")
        try PDFExport.write(deck: deck, to: temp, skipBlankSlides: true)
        defer { try? FileManager.default.removeItem(at: temp) }

        guard let pdf = PDFDocument(url: temp), pdf.pageCount > 0 else {
            throw CocoaError(.fileReadCorruptFile)
        }

        let printInfo = NSPrintInfo.shared.copy() as! NSPrintInfo
        printInfo.topMargin = 0
        printInfo.bottomMargin = 0
        printInfo.leftMargin = 0
        printInfo.rightMargin = 0
        printInfo.horizontalPagination = .fit
        printInfo.verticalPagination = .fit
        printInfo.isHorizontallyCentered = true
        printInfo.isVerticallyCentered = true
        printInfo.orientation = .landscape
        printInfo.paperSize = NSSize(width: 792, height: 612) // US Letter landscape

        guard let op = pdf.printOperation(for: printInfo, scalingMode: .pageScaleToFit, autoRotate: true) else {
            throw CocoaError(.fileWriteUnknown)
        }
        op.jobTitle = title.isEmpty ? "PresentDeck presentation" : title
        op.showsPrintPanel = true
        op.showsProgressPanel = true
        op.run()
    }
}
