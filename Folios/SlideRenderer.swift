import AppKit

enum SlideRenderer {
    static func draw(slide: FoliosSlide, in rect: CGRect, context: CGContext, selectedIDs: Set<String> = [], showChrome: Bool = false) {
        context.saveGState()
        context.clip(to: rect)
        let scaleX = rect.width / FoliosConstants.width
        let scaleY = rect.height / FoliosConstants.height
        context.translateBy(x: rect.minX, y: rect.minY)
        context.scaleBy(x: scaleX, y: scaleY)

        let bg = NSColor(hex: slide.background) ?? .white
        context.setFillColor(bg.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: FoliosConstants.width, height: FoliosConstants.height))

        for element in slide.elements {
            draw(element: element, in: context)
            if showChrome, selectedIDs.contains(element.id) {
                context.setStrokeColor(NSColor.systemBlue.cgColor)
                context.setLineWidth(2 / max(scaleX, 0.01))
                context.stroke(element.frame.insetBy(dx: -2, dy: -2))
            }
        }
        context.restoreGState()
    }

    static func image(of slide: FoliosSlide, size: CGSize, selectedIDs: Set<String> = [], showChrome: Bool = false) -> NSImage {
        let width = max(1, Int(size.width.rounded()))
        let height = max(1, Int(size.height.rounded()))
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return NSImage(size: size)
        }
        rep.size = size
        NSGraphicsContext.saveGraphicsState()
        if let ctx = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.current = ctx
            let cg = ctx.cgContext
            cg.translateBy(x: 0, y: size.height)
            cg.scaleBy(x: 1, y: -1)
            draw(slide: slide, in: CGRect(origin: .zero, size: size), context: cg, selectedIDs: selectedIDs, showChrome: showChrome)
        }
        NSGraphicsContext.restoreGraphicsState()
        let image = NSImage(size: size)
        image.addRepresentation(rep)
        return image
    }

    private static func draw(element: FoliosElement, in context: CGContext) {
        context.saveGState()
        let center = CGPoint(x: element.x + element.w / 2, y: element.y + element.h / 2)
        if element.rotate != 0 {
            context.translateBy(x: center.x, y: center.y)
            context.rotate(by: element.rotate * .pi / 180)
            context.translateBy(x: -center.x, y: -center.y)
        }

        switch element.kind {
        case .rect:
            fillStroke(element.frame, element: element, context: context)
        case .ellipse:
            let path = CGPath(ellipseIn: element.frame, transform: nil)
            fillStroke(path: path, element: element, context: context)
        case .line:
            context.setStrokeColor((NSColor(hex: element.stroke) ?? .black).cgColor)
            context.setLineWidth(max(1, element.strokeWidth))
            context.setLineCap(.round)
            context.move(to: CGPoint(x: element.x, y: element.y + element.h / 2))
            context.addLine(to: CGPoint(x: element.x + element.w, y: element.y + element.h / 2))
            context.strokePath()
        case .image:
            if let nsImage = RenderCache.decodedImage(for: element.src) ?? decodeImageUncached(element.src) {
                let target = element.frame
                context.saveGState()
                context.translateBy(x: target.minX, y: target.maxY)
                context.scaleBy(x: 1, y: -1)
                var rect = CGRect(x: 0, y: 0, width: target.width, height: target.height)
                if let cg = nsImage.cgImage(forProposedRect: &rect, context: nil, hints: [.interpolation: NSImageInterpolation.high]) {
                    context.interpolationQuality = .high
                    context.draw(cg, in: CGRect(x: 0, y: 0, width: target.width, height: target.height))
                }
                context.restoreGState()
            }
        case .text:
            drawText(element, in: context)
        }
        context.restoreGState()
    }

    private static func fillStroke(_ rect: CGRect, element: FoliosElement, context: CGContext) {
        if let fill = NSColor(hex: element.fill) {
            context.setFillColor(fill.cgColor)
            context.fill(rect)
        }
        if element.strokeWidth > 0, let stroke = NSColor(hex: element.stroke) {
            context.setStrokeColor(stroke.cgColor)
            context.setLineWidth(element.strokeWidth)
            context.stroke(rect)
        }
    }

    private static func fillStroke(path: CGPath, element: FoliosElement, context: CGContext) {
        context.addPath(path)
        if let fill = NSColor(hex: element.fill) {
            context.setFillColor(fill.cgColor)
            context.fillPath()
        }
        if element.strokeWidth > 0, let stroke = NSColor(hex: element.stroke) {
            context.addPath(path)
            context.setStrokeColor(stroke.cgColor)
            context.setLineWidth(element.strokeWidth)
            context.strokePath()
        }
    }

    private static func drawText(_ element: FoliosElement, in context: CGContext) {
        var traits: NSFontTraitMask = []
        if element.bold { traits.insert(.boldFontMask) }
        if element.italic { traits.insert(.italicFontMask) }
        let base = NSFont(name: element.font, size: element.size) ?? .systemFont(ofSize: element.size)
        let font = NSFontManager.shared.convert(base, toHaveTrait: traits)
        let color = NSColor(hex: element.color) ?? .black
        let paragraph = NSMutableParagraphStyle()
        switch element.align {
        case .left: paragraph.alignment = .left
        case .center: paragraph.alignment = .center
        case .right: paragraph.alignment = .right
        case .justify: paragraph.alignment = .justified
        }
        paragraph.lineHeightMultiple = element.leading
        var attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ]
        if element.underline { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
        if element.strike { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }

        var display = element.text
        if element.list == .bullet {
            display = element.text.split(separator: "\n", omittingEmptySubsequences: false).map { "• \($0)" }.joined(separator: "\n")
        } else if element.list == .number {
            display = element.text.split(separator: "\n", omittingEmptySubsequences: false)
                .enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
        }

        let ns = NSAttributedString(string: display, attributes: attributes)
        context.saveGState()
        context.translateBy(x: element.x, y: element.y + element.h)
        context.scaleBy(x: 1, y: -1)
        ns.draw(with: CGRect(x: 0, y: 0, width: element.w, height: element.h), options: [.usesLineFragmentOrigin, .usesFontLeading])
        context.restoreGState()
    }

    static func decodeImage(_ src: String) -> NSImage? {
        RenderCache.decodedImage(for: src) ?? decodeImageUncached(src)
    }

    static func decodeImageUncached(_ src: String) -> NSImage? {
        if src.hasPrefix("data:image/svg+xml,") {
            let encoded = String(src.dropFirst("data:image/svg+xml,".count))
            guard let decoded = encoded.removingPercentEncoding,
                  let data = decoded.data(using: .utf8) else { return nil }
            return renderSVG(data: data)
        }
        if src.hasPrefix("data:image/"), let comma = src.firstIndex(of: ",") {
            let b64 = String(src[src.index(after: comma)...])
            guard let data = Data(base64Encoded: b64, options: [.ignoreUnknownCharacters]) else { return nil }
            return NSImage(data: data)
        }
        return nil
    }

    private static func renderSVG(data: Data) -> NSImage? {
        if let image = NSImage(data: data), image.isValid { return image }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".svg")
        do {
            try data.write(to: url)
            let image = NSImage(contentsOf: url)
            try? FileManager.default.removeItem(at: url)
            return image
        } catch {
            return nil
        }
    }
}
