import AppKit

enum SlideRenderer {
    static func draw(
        slide: FoliosSlide,
        in rect: CGRect,
        context: CGContext,
        selectedIDs: Set<String> = [],
        showChrome: Bool = false,
        hiddenIDs: Set<String> = []
    ) {
        context.saveGState()
        context.clip(to: rect)
        let scaleX = rect.width / FoliosConstants.width
        let scaleY = rect.height / FoliosConstants.height
        context.translateBy(x: rect.minX, y: rect.minY)
        context.scaleBy(x: scaleX, y: scaleY)

        let bg = NSColor(hex: slide.background) ?? .white
        context.setFillColor(bg.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: FoliosConstants.width, height: FoliosConstants.height))

        for element in slide.elements where !hiddenIDs.contains(element.id) {
            draw(element: element, in: context)
            if showChrome, selectedIDs.contains(element.id) {
                drawSelectionChrome(for: element.frame, scale: max(scaleX, scaleY), in: context)
            }
        }
        context.restoreGState()
    }

    private static func drawSelectionChrome(for frame: CGRect, scale: CGFloat, in context: CGContext) {
        let line = max(1.5 / scale, 1)
        let handle = max(8 / scale, 6)
        context.setStrokeColor(NSColor(calibratedRed: 0.102, green: 0.451, blue: 0.910, alpha: 1).cgColor)
        context.setLineWidth(line)
        context.stroke(frame.insetBy(dx: -2 / scale, dy: -2 / scale))

        let points = [
            CGPoint(x: frame.minX, y: frame.minY),
            CGPoint(x: frame.midX, y: frame.minY),
            CGPoint(x: frame.maxX, y: frame.minY),
            CGPoint(x: frame.maxX, y: frame.midY),
            CGPoint(x: frame.maxX, y: frame.maxY),
            CGPoint(x: frame.midX, y: frame.maxY),
            CGPoint(x: frame.minX, y: frame.maxY),
            CGPoint(x: frame.minX, y: frame.midY)
        ]
        context.setFillColor(NSColor.white.cgColor)
        for p in points {
            let r = CGRect(x: p.x - handle / 2, y: p.y - handle / 2, width: handle, height: handle)
            context.fill(r)
            context.stroke(r)
        }
    }

    static func image(
        of slide: FoliosSlide,
        size: CGSize,
        selectedIDs: Set<String> = [],
        showChrome: Bool = false,
        hiddenIDs: Set<String> = [],
        scale: CGFloat = 1
    ) -> NSImage {
        let pixelScale = max(1, scale)
        let pointSize = CGSize(width: max(1, size.width), height: max(1, size.height))
        let pixelsWide = max(1, Int((pointSize.width * pixelScale).rounded()))
        let pixelsHigh = max(1, Int((pointSize.height * pixelScale).rounded()))
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelsWide,
            pixelsHigh: pixelsHigh,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return NSImage(size: pointSize)
        }
        // Keep logical size in points; pixelsWide/High carry Retina density.
        rep.size = pointSize
        NSGraphicsContext.saveGraphicsState()
        if let ctx = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.current = ctx
            let cg = ctx.cgContext
            // Flip into top-left origin while staying in point space (NSBitmapImageRep maps points→pixels).
            cg.translateBy(x: 0, y: pointSize.height)
            cg.scaleBy(x: 1, y: -1)
            draw(
                slide: slide,
                in: CGRect(origin: .zero, size: pointSize),
                context: cg,
                selectedIDs: selectedIDs,
                showChrome: showChrome,
                hiddenIDs: hiddenIDs
            )
        }
        NSGraphicsContext.restoreGraphicsState()
        let image = NSImage(size: pointSize)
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
