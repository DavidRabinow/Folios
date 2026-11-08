import AppKit

enum PDFExport {
    /// True when a slide has nothing worth printing (no elements / empty text-only).
    static func isVisuallyBlank(_ slide: FoliosSlide) -> Bool {
        if slide.elements.isEmpty { return true }
        return slide.elements.allSatisfy { el in
            switch el.kind {
            case .text:
                return el.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            case .image:
                return el.src.isEmpty
            case .rect, .ellipse:
                // Treat zero-size shapes as blank.
                return el.w < 2 || el.h < 2
            case .line:
                return el.w < 2 && el.h < 2
            }
        }
    }

    static func printableSlides(in deck: FoliosDeck) -> [FoliosSlide] {
        let filtered = deck.slides.filter { !isVisuallyBlank($0) }
        // Never print an empty PDF — fall back to all slides if everything was filtered.
        return filtered.isEmpty ? deck.slides : filtered
    }

    static func write(deck: FoliosDeck, to url: URL, skipBlankSlides: Bool = true) throws {
        let slides = skipBlankSlides ? printableSlides(in: deck) : deck.slides
        // US Letter landscape in points (72 dpi): fills print preview without tiny letterboxed slides.
        let pageSize = CGSize(width: 792, height: 612) // 11" × 8.5"
        var mediaBox = CGRect(origin: .zero, size: pageSize)
        guard let consumer = CGDataConsumer(url: url as CFURL),
              let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }

        for slide in slides {
            var box = mediaBox
            context.beginPage(mediaBox: &box)
            // Fit 16:9 slide into letter landscape, letterbox only if needed (usually width-limited).
            let slideAspect = FoliosConstants.width / FoliosConstants.height
            let pageAspect = pageSize.width / pageSize.height
            let drawSize: CGSize
            if slideAspect > pageAspect {
                drawSize = CGSize(width: pageSize.width, height: pageSize.width / slideAspect)
            } else {
                drawSize = CGSize(width: pageSize.height * slideAspect, height: pageSize.height)
            }
            let origin = CGPoint(
                x: (pageSize.width - drawSize.width) / 2,
                y: (pageSize.height - drawSize.height) / 2
            )
            // Fill paper white first so letterbox bars are clean.
            context.setFillColor(NSColor.white.cgColor)
            context.fill(box)
            // PDF context origin is bottom-left; Folios draw is top-left after flip.
            context.saveGState()
            context.translateBy(x: origin.x, y: origin.y + drawSize.height)
            context.scaleBy(x: 1, y: -1)
            SlideRenderer.draw(slide: slide, in: CGRect(origin: .zero, size: drawSize), context: context)
            context.restoreGState()
            context.endPage()
        }
        context.closePDF()
    }
}
