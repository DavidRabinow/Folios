import AppKit

enum PDFExport {
    static func write(deck: FoliosDeck, to url: URL) throws {
        let pageSize = CGSize(width: FoliosConstants.width, height: FoliosConstants.height)
        var mediaBox = CGRect(origin: .zero, size: pageSize)
        guard let consumer = CGDataConsumer(url: url as CFURL),
              let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }

        for slide in deck.slides {
            var box = mediaBox
            context.beginPage(mediaBox: &box)
            // PDF context origin is bottom-left; Folios is top-left.
            context.translateBy(x: 0, y: pageSize.height)
            context.scaleBy(x: 1, y: -1)
            SlideRenderer.draw(slide: slide, in: CGRect(origin: .zero, size: pageSize), context: context)
            context.endPage()
        }
        context.closePDF()
    }
}
