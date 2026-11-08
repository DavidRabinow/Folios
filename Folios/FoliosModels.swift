import Foundation
import AppKit

enum FoliosConstants {
    static let width: CGFloat = 1280
    static let height: CGFloat = 720
    static let fonts = [
        "Arial", "Helvetica Neue", "Helvetica", "Georgia", "Times New Roman",
        "Verdana", "Trebuchet MS", "Courier New", "Avenir Next", "Futura",
        "Palatino", "Gill Sans", "Optima", "Menlo"
    ]
}

enum ElementKind: String, Codable, CaseIterable {
    case text, image, rect, ellipse, line
}

enum TextAlign: String, Codable {
    case left, center, right, justify
}

enum ListStyle: String, Codable {
    case none, bullet, number
}

struct FoliosElement: Identifiable, Codable, Equatable {
    var id: String
    var kind: ElementKind
    var x: CGFloat
    var y: CGFloat
    var w: CGFloat
    var h: CGFloat
    var rotate: CGFloat
    var fill: String
    var stroke: String
    var strokeWidth: CGFloat
    var text: String
    var font: String
    var size: CGFloat
    var bold: Bool
    var italic: Bool
    var underline: Bool
    var strike: Bool
    var leading: CGFloat
    var list: ListStyle
    var color: String
    var align: TextAlign
    var src: String

    var frame: CGRect { CGRect(x: x, y: y, width: w, height: h) }

    static func make(
        _ kind: ElementKind,
        x: CGFloat = 100,
        y: CGFloat = 100,
        w: CGFloat = 300,
        h: CGFloat = 160,
        values: (inout FoliosElement) -> Void = { _ in }
    ) -> FoliosElement {
        var element = FoliosElement(
            id: UUID().uuidString,
            kind: kind,
            x: x, y: y, w: w, h: h,
            rotate: 0,
            fill: "#c9ddfc",
            stroke: "#214b94",
            strokeWidth: 0,
            text: "",
            font: "Arial",
            size: 36,
            bold: false,
            italic: false,
            underline: false,
            strike: false,
            leading: 1.16,
            list: .none,
            color: "#202124",
            align: .left,
            src: ""
        )
        values(&element)
        return element
    }
}

struct FoliosSlide: Identifiable, Codable, Equatable {
    var id: String
    var background: String
    var elements: [FoliosElement]
    var notes: String

    /// Cheap revision token for thumbnail caching.
    var contentToken: Int {
        var hasher = Hasher()
        hasher.combine(background)
        hasher.combine(notes)
        hasher.combine(elements.count)
        for element in elements {
            hasher.combine(element.id)
            hasher.combine(element.kind)
            hasher.combine(element.x)
            hasher.combine(element.y)
            hasher.combine(element.w)
            hasher.combine(element.h)
            hasher.combine(element.rotate)
            hasher.combine(element.text)
            hasher.combine(element.src.count)
            hasher.combine(element.fill)
            hasher.combine(element.stroke)
            hasher.combine(element.strokeWidth)
            hasher.combine(element.color)
            hasher.combine(element.size)
            hasher.combine(element.font)
            hasher.combine(element.bold)
            hasher.combine(element.italic)
            hasher.combine(element.underline)
            hasher.combine(element.align.rawValue)
        }
        return hasher.finalize()
    }

    static func blank(background: String = "#ffffff", elements: [FoliosElement] = [], notes: String = "") -> FoliosSlide {
        FoliosSlide(id: UUID().uuidString, background: background, elements: elements, notes: notes)
    }
}

struct FoliosDeck: Codable, Equatable {
    var version: Int
    var title: String
    var slides: [FoliosSlide]

    static let empty = FoliosDeck(version: 1, title: "Untitled presentation", slides: [.blank()])

    static func layout(_ name: String) -> FoliosSlide {
        switch name {
        case "title":
            return .blank(elements: [
                .make(.text, x: 115, y: 248, w: 1050, h: 100) {
                    $0.text = "Click to edit title"; $0.size = 70; $0.align = .center
                },
                .make(.text, x: 150, y: 360, w: 980, h: 85) {
                    $0.text = "Click to edit subtitle"; $0.size = 35; $0.align = .center; $0.color = "#566474"
                }
            ])
        case "body":
            return .blank(elements: [
                .make(.text, x: 72, y: 62, w: 1136, h: 95) { $0.text = "Click to edit title"; $0.size = 62 },
                .make(.text, x: 75, y: 199, w: 1130, h: 423) { $0.text = "Click to edit body text"; $0.size = 36 }
            ])
        case "two":
            return .blank(elements: [
                .make(.text, x: 72, y: 62, w: 1136, h: 95) { $0.text = "Click to edit title"; $0.size = 62 },
                .make(.text, x: 75, y: 199, w: 530, h: 423) { $0.text = "Click to edit left column"; $0.size = 34 },
                .make(.text, x: 675, y: 199, w: 530, h: 423) { $0.text = "Click to edit right column"; $0.size = 34 }
            ])
        default:
            return .blank()
        }
    }
}

enum FoliosDocumentError: LocalizedError {
    case unsupported
    case invalidSlide
    case unsupportedObject
    case unsupportedImage

    var errorDescription: String? {
        switch self {
        case .unsupported: return "This is not a supported Folios deck."
        case .invalidSlide: return "This deck contains an invalid slide."
        case .unsupportedObject: return "This deck contains an unsupported object."
        case .unsupportedImage: return "This deck contains an unsupported image."
        }
    }
}

enum FoliosCodec {
    static func normalize(_ deck: FoliosDeck) throws -> FoliosDeck {
        guard deck.version == 1, !deck.slides.isEmpty, deck.slides.count <= 200 else {
            throw FoliosDocumentError.unsupported
        }
        let title = String(deck.title.prefix(110)).isEmpty ? "Untitled presentation" : String(deck.title.prefix(110))
        let slides = try deck.slides.map { slide -> FoliosSlide in
            guard slide.elements.count <= 500 else { throw FoliosDocumentError.invalidSlide }
            let elements = try slide.elements.map { element -> FoliosElement in
                guard ElementKind.allCases.contains(element.kind) else { throw FoliosDocumentError.unsupportedObject }
                if element.kind == .image {
                    guard isAllowedImage(element.src) else { throw FoliosDocumentError.unsupportedImage }
                }
                var next = element
                next.id = element.id.isEmpty ? UUID().uuidString : element.id
                next.x = clamp(element.x, -FoliosConstants.width * 2, FoliosConstants.width * 3)
                next.y = clamp(element.y, -FoliosConstants.height * 2, FoliosConstants.height * 3)
                next.w = clamp(element.w, 1, FoliosConstants.width * 4)
                next.h = clamp(element.h, 1, FoliosConstants.height * 4)
                next.rotate = clamp(element.rotate, -360, 360)
                next.fill = sanitizeColor(element.fill, "#c9ddfc")
                next.stroke = sanitizeColor(element.stroke, "#214b94")
                next.strokeWidth = clamp(element.strokeWidth, 0, 20)
                next.text = String(element.text.prefix(20_000))
                // Keep imported typefaces when the Mac can resolve them; otherwise fall back.
                if FoliosConstants.fonts.contains(element.font) || NSFont(name: element.font, size: 12) != nil {
                    next.font = element.font
                } else {
                    next.font = "Arial"
                }
                next.size = clamp(element.size, 6, 400)
                next.leading = clamp(element.leading, 0.8, 3)
                next.color = sanitizeColor(element.color, "#202124")
                next.src = element.kind == .image ? element.src : ""
                return next
            }
            return FoliosSlide(
                id: slide.id.isEmpty ? UUID().uuidString : slide.id,
                background: sanitizeColor(slide.background, "#ffffff"),
                elements: elements,
                notes: String(slide.notes.prefix(20_000))
            )
        }
        return FoliosDeck(version: 1, title: title, slides: slides)
    }

    static func decode(_ data: Data) throws -> FoliosDeck {
        let decoder = JSONDecoder()
        let raw = try decoder.decode(FoliosDeck.self, from: data)
        return try normalize(raw)
    }

    static func encode(_ deck: FoliosDeck) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(try normalize(deck))
    }

    private static func clamp(_ value: CGFloat, _ minV: CGFloat, _ maxV: CGFloat) -> CGFloat {
        min(maxV, max(minV, value))
    }

    private static func sanitizeColor(_ value: String, _ fallback: String) -> String {
        let pattern = #"^#[0-9a-fA-F]{6}$"#
        return value.range(of: pattern, options: .regularExpression) != nil ? value : fallback
    }

    static func isAllowedImage(_ value: String) -> Bool {
        if value == FieldNotesArtwork.dataURL { return true }
        if value.hasPrefix("data:image/svg+xml,") || value.hasPrefix("data:image/svg+xml;utf8,") {
            return value.count <= 10_000_000
        }
        let pattern = #"^data:image/(?:png|jpeg|webp|gif|avif);base64,[A-Za-z0-9+/=]+$"#
        return value.range(of: pattern, options: .regularExpression) != nil && value.count <= 10_000_000
    }
}

extension NSColor {
    convenience init?(hex: String) {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if cleaned.hasPrefix("#") { cleaned.removeFirst() }
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else { return nil }
        let r = CGFloat((value & 0xFF0000) >> 16) / 255
        let g = CGFloat((value & 0x00FF00) >> 8) / 255
        let b = CGFloat(value & 0x0000FF) / 255
        self.init(calibratedRed: r, green: g, blue: b, alpha: 1)
    }
}
