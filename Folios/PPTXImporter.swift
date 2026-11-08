import Foundation
import AppKit
import UniformTypeIdentifiers

enum PPTXImporter {
    enum ImportError: LocalizedError {
        case notAPPTX, unzipFailed, noSlides
        var errorDescription: String? {
            switch self {
            case .notAPPTX: return "This is not a PowerPoint (.pptx) file."
            case .unzipFailed: return "Could not read the PowerPoint package."
            case .noSlides: return "This presentation has no slides."
            }
        }
    }

    static var powerpointType: UTType {
        UTType(filenameExtension: "pptx")
            ?? UTType(importedAs: "org.openxmlformats.presentationml.presentation")
    }

    static func looksLikePPTX(_ data: Data) -> Bool {
        data.count > 4 && data[0] == 0x50 && data[1] == 0x4B
    }

    static func importDeck(from url: URL) throws -> FoliosDeck {
        try importDeck(data: Data(contentsOf: url), titleHint: url.deletingPathExtension().lastPathComponent)
    }

    static func importDeck(data: Data, titleHint: String = "Imported presentation") throws -> FoliosDeck {
        guard looksLikePPTX(data) else { throw ImportError.notAPPTX }

        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("folios-pptx-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let zipURL = tempRoot.appendingPathComponent("deck.pptx")
        try data.write(to: zipURL)
        let pkg = tempRoot.appendingPathComponent("pkg", isDirectory: true)
        try unzip(zipURL, into: pkg)

        let theme = ThemeColors.load(from: pkg)
        let slideURLs = try orderedSlideURLs(in: pkg)
        guard !slideURLs.isEmpty else { throw ImportError.noSlides }

        var slides: [FoliosSlide] = []
        slides.reserveCapacity(slideURLs.count)
        for slideURL in slideURLs {
            slides.append(parseSlide(at: slideURL, packageRoot: pkg, theme: theme))
        }

        let title = presentationTitle(in: pkg) ?? titleHint
        return try FoliosCodec.normalize(FoliosDeck(version: 1, title: title, slides: slides))
    }

    // MARK: - Package helpers

    private static func unzip(_ zipURL: URL, into destination: URL) throws {
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        process.arguments = ["-qq", "-o", zipURL.path, "-d", destination.path]
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw ImportError.unzipFailed }
    }

    private static func orderedSlideURLs(in pkg: URL) throws -> [URL] {
        let presentationURL = pkg.appendingPathComponent("ppt/presentation.xml")
        let relsURL = pkg.appendingPathComponent("ppt/_rels/presentation.xml.rels")
        let slidesDir = pkg.appendingPathComponent("ppt/slides", isDirectory: true)

        func fallback() -> [URL] {
            ((try? FileManager.default.contentsOfDirectory(at: slidesDir, includingPropertiesForKeys: nil)) ?? [])
                .filter { $0.pathExtension == "xml" && $0.lastPathComponent.hasPrefix("slide") }
                .sorted { slideIndex($0.lastPathComponent) < slideIndex($1.lastPathComponent) }
        }

        guard FileManager.default.fileExists(atPath: presentationURL.path) else { return fallback() }

        let rels = loadRelationships(relsURL)
        guard let xml = try? XMLDocument(contentsOf: presentationURL, options: []) else { return fallback() }
        let sldIds = (try? xml.nodes(forXPath: "//*[local-name()='sldId']")) ?? []
        var urls: [URL] = []
        for node in sldIds {
            guard let element = node as? XMLElement else { continue }
            let rid = element.attribute(forName: "r:id")?.stringValue
                ?? element.attribute(forLocalName: "id", uri: "http://schemas.openxmlformats.org/officeDocument/2006/relationships")?.stringValue
            guard let rid, let target = rels[rid] else { continue }
            let cleaned = target.hasPrefix("/") ? String(target.dropFirst()) : target
            let url = pkg.appendingPathComponent("ppt").appendingPathComponent(cleaned).standardizedFileURL
            if FileManager.default.fileExists(atPath: url.path) { urls.append(url) }
        }
        return urls.isEmpty ? fallback() : urls
    }

    private static func slideIndex(_ name: String) -> Int {
        Int(name.filter(\.isNumber)) ?? 0
    }

    private static func presentationTitle(in pkg: URL) -> String? {
        let core = pkg.appendingPathComponent("docProps/core.xml")
        guard let xml = try? XMLDocument(contentsOf: core, options: []),
              let node = try? xml.nodes(forXPath: "//*[local-name()='title']").first,
              let value = node.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else { return nil }
        return value
    }

    private static func loadRelationships(_ url: URL) -> [String: String] {
        guard FileManager.default.fileExists(atPath: url.path),
              let xml = try? XMLDocument(contentsOf: url, options: []),
              let nodes = try? xml.nodes(forXPath: "//*[local-name()='Relationship']") else { return [:] }
        var map: [String: String] = [:]
        for node in nodes {
            guard let el = node as? XMLElement,
                  let id = el.attribute(forName: "Id")?.stringValue,
                  let target = el.attribute(forName: "Target")?.stringValue else { continue }
            map[id] = target
        }
        return map
    }

    // MARK: - Coordinate space

    /// Standard 16:9 OOXML slide size in EMUs (13.333" × 7.5").
    private static let emuW: CGFloat = 12_192_000
    private static let emuH: CGFloat = 6_858_000
    /// 96 CSS-px per inch → 1pt = 96/72 px on our 1280×720 canvas.
    private static let ptToPx: CGFloat = 96.0 / 72.0

    private struct Xfrm {
        var x: CGFloat = 0
        var y: CGFloat = 0
        var w: CGFloat = 0
        var h: CGFloat = 0
        var chX: CGFloat = 0
        var chY: CGFloat = 0
        var chW: CGFloat = 0
        var chH: CGFloat = 0
        var rot: CGFloat = 0
    }

    private struct GroupFrame {
        var x: CGFloat
        var y: CGFloat
        var w: CGFloat
        var h: CGFloat
        var chX: CGFloat
        var chY: CGFloat
        var chW: CGFloat
        var chH: CGFloat

        func map(_ child: Xfrm) -> (x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat) {
            let sx = chW == 0 ? 1 : w / chW
            let sy = chH == 0 ? 1 : h / chH
            return (
                x + (child.x - chX) * sx,
                y + (child.y - chY) * sy,
                child.w * sx,
                child.h * sy
            )
        }
    }

    // MARK: - Slide parse

    private static func parseSlide(at url: URL, packageRoot: URL, theme: ThemeColors) -> FoliosSlide {
        guard let xml = try? XMLDocument(contentsOf: url, options: [.nodePreserveAll]),
              let root = xml.rootElement() else {
            return .blank()
        }

        let relsName = url.deletingPathExtension().lastPathComponent + ".xml.rels"
        let relsURL = url.deletingLastPathComponent().appendingPathComponent("_rels").appendingPathComponent(relsName)
        let rels = loadRelationships(relsURL)

        var background = "#ffffff"
        var elements: [FoliosElement] = []

        if let bg = find(root, localName: "bg") {
            if let bgClr = color(from: bg, theme: theme) {
                background = bgClr
            }
            // Full-bleed background images (common in Google Slides exports).
            if let blip = find(bg, localName: "blip"),
               let embed = blip.attribute(forName: "r:embed")?.stringValue
                ?? blip.attribute(forLocalName: "embed", uri: "http://schemas.openxmlformats.org/officeDocument/2006/relationships")?.stringValue,
               let target = rels[embed],
               let mediaURL = resolve(target: target, base: url.deletingLastPathComponent(), packageRoot: packageRoot),
               let data = try? Data(contentsOf: mediaURL) {
                let mime: String
                switch mediaURL.pathExtension.lowercased() {
                case "png": mime = "image/png"
                case "jpg", "jpeg": mime = "image/jpeg"
                case "gif": mime = "image/gif"
                case "webp": mime = "image/webp"
                default: mime = "image/png"
                }
                let src = "data:\(mime);base64," + data.base64EncodedString()
                if FoliosCodec.isAllowedImage(src) {
                    elements.append(.make(.image, x: 0, y: 0, w: FoliosConstants.width, h: FoliosConstants.height) {
                        $0.src = src
                    })
                }
            }
        }

        if let spTree = find(root, localName: "spTree") {
            walk(spTree, parentGroup: nil, rels: rels, slideURL: url, packageRoot: packageRoot, theme: theme, into: &elements)
        }

        // Notes
        var notes = ""
        if let notesTarget = rels.first(where: { $0.value.lowercased().contains("notesSlide") })?.value {
            let notesURL = resolve(target: notesTarget, base: url.deletingLastPathComponent(), packageRoot: packageRoot)
            if let notesURL, let nxml = try? XMLDocument(contentsOf: notesURL, options: []) {
                let texts = allText(in: nxml.rootElement())
                notes = texts.joined(separator: "\n")
            }
        }

        if elements.isEmpty {
            let texts = allText(in: root).filter { !$0.isEmpty }
            if !texts.isEmpty {
                elements.append(.make(.text, x: 72, y: 72, w: 1136, h: 576) {
                    $0.text = texts.joined(separator: "\n"); $0.size = 28
                })
            }
        }

        return .blank(background: background, elements: elements, notes: notes)
    }

    private static func walk(
        _ node: XMLElement,
        parentGroup: GroupFrame?,
        rels: [String: String],
        slideURL: URL,
        packageRoot: URL,
        theme: ThemeColors,
        into elements: inout [FoliosElement]
    ) {
        for child in elementChildren(node) {
            switch local(child) {
            case "sp":
                elements.append(contentsOf: parseShape(child, parentGroup: parentGroup, theme: theme))
            case "pic":
                if let el = parsePicture(child, parentGroup: parentGroup, rels: rels, slideURL: slideURL, packageRoot: packageRoot) {
                    elements.append(el)
                }
            case "cxnSp":
                if let el = parseConnector(child, parentGroup: parentGroup, theme: theme) {
                    elements.append(el)
                }
            case "grpSp":
                guard let xfrmEl = findInProps(child, propNames: ["grpSpPr"], childName: "xfrm"),
                      let xfrm = readXfrm(xfrmEl) else {
                    // Still walk children with parent transform
                    walk(child, parentGroup: parentGroup, rels: rels, slideURL: slideURL, packageRoot: packageRoot, theme: theme, into: &elements)
                    continue
                }
                let mapped: (CGFloat, CGFloat, CGFloat, CGFloat)
                if let parentGroup {
                    mapped = parentGroup.map(xfrm)
                } else {
                    mapped = (emuX(xfrm.x), emuY(xfrm.y), emuW(xfrm.w), emuH(xfrm.h))
                }
                let frame = GroupFrame(
                    x: mapped.0, y: mapped.1, w: mapped.2, h: mapped.3,
                    chX: xfrm.chX, chY: xfrm.chY, chW: max(xfrm.chW, 1), chH: max(xfrm.chH, 1)
                )
                walk(child, parentGroup: frame, rels: rels, slideURL: slideURL, packageRoot: packageRoot, theme: theme, into: &elements)
            default:
                continue
            }
        }
    }

    // MARK: - Shape / pic / connector

    private static func parseShape(_ sp: XMLElement, parentGroup: GroupFrame?, theme: ThemeColors) -> [FoliosElement] {
        guard let xfrmEl = findInProps(sp, propNames: ["spPr"], childName: "xfrm"),
              let xfrm = readXfrm(xfrmEl) else { return [] }

        let frame = absoluteFrame(xfrm, parentGroup: parentGroup)
        guard frame.width > 0.5, frame.height > 0.5 else { return [] }

        let paragraphs = collectParagraphs(from: sp, theme: theme)
        let joined = paragraphs.map(\.text).joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let prst = findInProps(sp, propNames: ["spPr"], childName: "prstGeom")?.attribute(forName: "prst")?.stringValue
        let shapeFill = directShapeFill(sp, theme: theme)
        let lineFill = color(from: find(findInProps(sp, propNames: ["spPr"], childName: "ln"), localName: "solidFill"), theme: theme)
        let lineW = lineWidth(from: findInProps(sp, propNames: ["spPr"], childName: "ln"))
        let hasNoFill = findInProps(sp, propNames: ["spPr"], childName: "noFill") != nil

        if !joined.isEmpty {
            var out: [FoliosElement] = []
            let run = paragraphs.flatMap(\.runs).first
            let fontSize = max(8, min(400, (run?.sizePt ?? inferredSize(for: frame.height)) * ptToPx))
            let textColor = run?.color ?? "#202124"
            // Only draw a filled backdrop when it's clearly a panel, not the text color stuffed into spPr.
            if let shapeFill, !hasNoFill, shapeFill.lowercased() != textColor.lowercased(), shapeFill.lowercased() != "#ffffff" {
                out.append(.make(.rect, x: frame.origin.x, y: frame.origin.y, w: frame.width, h: frame.height) {
                    $0.fill = shapeFill
                    $0.strokeWidth = 0
                })
            }
            let align = paragraphs.first?.align ?? .left
            let font = mappedFont(run?.font)
            let anchor = find(sp, localName: "bodyPr")?.attribute(forName: "anchor")?.stringValue ?? "t"
            let fullText = paragraphs.map(\.text).joined(separator: "\n")

            // Estimate wrapped lines so Google-exported single-paragraph titles aren't clipped.
            let avgChar = max(fontSize * 0.52, 1)
            let paraLines: CGFloat = paragraphs.reduce(0) { sum, para in
                let chars = max(para.text.count, 1)
                let wrapped = ceil(CGFloat(chars) * avgChar / max(frame.width, 1))
                return sum + max(1, wrapped)
            }
            let textHeight = max(frame.height, fontSize * 1.28 * max(paraLines, 1) + 4)

            var y = frame.origin.y
            if anchor == "ctr" {
                y += max(0, (frame.height - min(frame.height, fontSize * 1.28 * paraLines)) / 2)
            } else if anchor == "b" {
                y += max(0, frame.height - min(frame.height, fontSize * 1.28 * paraLines))
            }

            out.append(.make(.text, x: frame.origin.x, y: y, w: frame.width, h: textHeight) {
                $0.text = fullText
                $0.size = fontSize
                $0.color = textColor
                $0.bold = run?.bold ?? false
                $0.italic = run?.italic ?? false
                $0.underline = run?.underline ?? false
                $0.align = align
                $0.font = font
                $0.leading = 1.15
            })
            return out
        }

        if prst == "ellipse" || prst == "oval" {
            return [.make(.ellipse, x: frame.origin.x, y: frame.origin.y, w: frame.width, h: frame.height) {
                $0.fill = shapeFill ?? "#c9ddfc"
                if let lineFill { $0.stroke = lineFill; $0.strokeWidth = max(lineW, 0) }
            }]
        }
        if prst == "line" {
            return [.make(.line, x: frame.origin.x, y: frame.origin.y, w: max(frame.width, 4), h: max(frame.height, 4)) {
                $0.stroke = lineFill ?? shapeFill ?? "#202124"
                $0.strokeWidth = max(1, lineW)
            }]
        }
        if hasNoFill && lineFill == nil { return [] }
        if shapeFill != nil || lineFill != nil || prst == "rect" || prst == "roundRect" {
            return [.make(.rect, x: frame.origin.x, y: frame.origin.y, w: frame.width, h: frame.height) {
                $0.fill = shapeFill ?? "#ffffff"
                if shapeFill == nil { $0.strokeWidth = 0 }
                if let lineFill { $0.stroke = lineFill; $0.strokeWidth = max(lineW, 0) }
            }]
        }
        return []
    }

    private static func directShapeFill(_ sp: XMLElement, theme: ThemeColors) -> String? {
        guard let spPr = directChild(sp, "spPr") else { return nil }
        if directChild(spPr, "noFill") != nil { return nil }
        // Prefer solidFill that is a direct child of spPr (not under ln).
        if let solid = directChild(spPr, "solidFill") {
            return color(from: solid, theme: theme)
        }
        return nil
    }

    private static func parsePicture(
        _ pic: XMLElement,
        parentGroup: GroupFrame?,
        rels: [String: String],
        slideURL: URL,
        packageRoot: URL
    ) -> FoliosElement? {
        guard let xfrmEl = findInProps(pic, propNames: ["spPr", "picPr"], childName: "xfrm") ?? find(pic, localName: "xfrm"),
              let xfrm = readXfrm(xfrmEl) else { return nil }
        let frame = absoluteFrame(xfrm, parentGroup: parentGroup)
        guard frame.width > 1, frame.height > 1 else { return nil }

        guard let blip = find(pic, localName: "blip") else { return nil }
        let embed = blip.attribute(forName: "r:embed")?.stringValue
            ?? blip.attribute(forLocalName: "embed", uri: "http://schemas.openxmlformats.org/officeDocument/2006/relationships")?.stringValue
        guard let embed, let target = rels[embed] else { return nil }
        guard let mediaURL = resolve(target: target, base: slideURL.deletingLastPathComponent(), packageRoot: packageRoot),
              let data = try? Data(contentsOf: mediaURL) else { return nil }

        let mime: String
        switch mediaURL.pathExtension.lowercased() {
        case "png": mime = "image/png"
        case "jpg", "jpeg": mime = "image/jpeg"
        case "gif": mime = "image/gif"
        case "webp": mime = "image/webp"
        default: mime = "image/png"
        }
        let src = "data:\(mime);base64," + data.base64EncodedString()
        guard FoliosCodec.isAllowedImage(src) else { return nil }
        return .make(.image, x: frame.origin.x, y: frame.origin.y, w: frame.width, h: frame.height) {
            $0.src = src
        }
    }

    private static func parseConnector(_ sp: XMLElement, parentGroup: GroupFrame?, theme: ThemeColors) -> FoliosElement? {
        guard let xfrmEl = findInProps(sp, propNames: ["spPr"], childName: "xfrm"),
              let xfrm = readXfrm(xfrmEl) else { return nil }
        let frame = absoluteFrame(xfrm, parentGroup: parentGroup)
        let lineFill = color(from: find(findInProps(sp, propNames: ["spPr"], childName: "ln"), localName: "solidFill"), theme: theme)
        let lineW = lineWidth(from: findInProps(sp, propNames: ["spPr"], childName: "ln"))
        return .make(.line, x: frame.origin.x, y: frame.origin.y, w: max(frame.width, 4), h: max(frame.height, 4)) {
            $0.stroke = lineFill ?? "#202124"
            $0.strokeWidth = max(1, lineW)
        }
    }

    // MARK: - Geometry helpers

    private static func absoluteFrame(_ xfrm: Xfrm, parentGroup: GroupFrame?) -> CGRect {
        if let parentGroup {
            let m = parentGroup.map(xfrm)
            return CGRect(x: m.x, y: m.y, width: max(m.w, 1), height: max(m.h, 1))
        }
        return CGRect(x: emuX(xfrm.x), y: emuY(xfrm.y), width: max(emuW(xfrm.w), 1), height: max(emuH(xfrm.h), 1))
    }

    private static func emuX(_ v: CGFloat) -> CGFloat { v / emuW * FoliosConstants.width }
    private static func emuY(_ v: CGFloat) -> CGFloat { v / emuH * FoliosConstants.height }
    private static func emuW(_ v: CGFloat) -> CGFloat { v / emuW * FoliosConstants.width }
    private static func emuH(_ v: CGFloat) -> CGFloat { v / emuH * FoliosConstants.height }

    private static func readXfrm(_ el: XMLElement) -> Xfrm? {
        var x = Xfrm()
        if let rot = el.attribute(forName: "rot")?.stringValue, let r = Double(rot) {
            x.rot = CGFloat(r) / 60000.0 // OOXML rot is 1/60000 degree
        }
        for child in elementChildren(el) {
            switch local(child) {
            case "off":
                x.x = CGFloat(Double(child.attribute(forName: "x")?.stringValue ?? "0") ?? 0)
                x.y = CGFloat(Double(child.attribute(forName: "y")?.stringValue ?? "0") ?? 0)
            case "ext":
                x.w = CGFloat(Double(child.attribute(forName: "cx")?.stringValue ?? "0") ?? 0)
                x.h = CGFloat(Double(child.attribute(forName: "cy")?.stringValue ?? "0") ?? 0)
            case "chOff":
                x.chX = CGFloat(Double(child.attribute(forName: "x")?.stringValue ?? "0") ?? 0)
                x.chY = CGFloat(Double(child.attribute(forName: "y")?.stringValue ?? "0") ?? 0)
            case "chExt":
                x.chW = CGFloat(Double(child.attribute(forName: "cx")?.stringValue ?? "0") ?? 0)
                x.chH = CGFloat(Double(child.attribute(forName: "cy")?.stringValue ?? "0") ?? 0)
            default: break
            }
        }
        return x
    }

    // MARK: - Text

    private struct TextRun {
        var text: String
        var sizePt: CGFloat?
        var color: String?
        var bold: Bool
        var italic: Bool
        var underline: Bool
        var font: String?
    }

    private struct Paragraph {
        var text: String
        var align: TextAlign
        var runs: [TextRun]
    }

    private static func collectParagraphs(from sp: XMLElement, theme: ThemeColors) -> [Paragraph] {
        guard let txBody = find(sp, localName: "txBody") else { return [] }
        var paragraphs: [Paragraph] = []
        for p in elementChildren(txBody) where local(p) == "p" {
            var runs: [TextRun] = []
            var align: TextAlign = .left
            if let algn = find(p, localName: "pPr")?.attribute(forName: "algn")?.stringValue {
                switch algn {
                case "ctr": align = .center
                case "r": align = .right
                case "just": align = .justify
                default: align = .left
                }
            }
            for child in elementChildren(p) where local(child) == "r" {
                let t = find(child, localName: "t")?.stringValue ?? ""
                let rPr = find(child, localName: "rPr")
                let sz = rPr?.attribute(forName: "sz")?.stringValue.flatMap(Double.init).map { CGFloat($0) / 100.0 }
                let bold = rPr?.attribute(forName: "b")?.stringValue == "1"
                let italic = rPr?.attribute(forName: "i")?.stringValue == "1"
                let underline = (rPr?.attribute(forName: "u")?.stringValue).map { $0 != "none" } ?? false
                let runColor = color(from: find(rPr, localName: "solidFill"), theme: theme)
                let font = find(rPr, localName: "latin")?.attribute(forName: "typeface")?.stringValue
                    ?? find(rPr, localName: "ea")?.attribute(forName: "typeface")?.stringValue
                runs.append(TextRun(text: t, sizePt: sz, color: runColor, bold: bold, italic: italic, underline: underline, font: font))
            }
            if runs.isEmpty { continue }
            paragraphs.append(Paragraph(text: runs.map(\.text).joined(), align: align, runs: runs))
        }
        return paragraphs.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private static func inferredSize(for boxHeight: CGFloat) -> CGFloat {
        max(10, min(72, boxHeight * 0.55 / ptToPx))
    }

    private static func mappedFont(_ name: String?) -> String {
        guard let name, !name.isEmpty else { return "Arial" }
        if FoliosConstants.fonts.contains(name) { return name }
        if NSFont(name: name, size: 12) != nil { return name }
        let lower = name.lowercased()
        if lower.contains("georgia") { return "Georgia" }
        if lower.contains("times") || lower.contains("libre baskerville") || lower.contains("playfair") { return "Times New Roman" }
        if lower.contains("courier") { return "Courier New" }
        if lower.contains("trebuchet") { return "Trebuchet MS" }
        if lower.contains("verdana") { return "Verdana" }
        if lower.contains("helvetica") || lower.contains("arial") { return "Helvetica Neue" }
        if lower.contains("futura") { return "Futura" }
        if lower.contains("optima") { return "Optima" }
        if lower.contains("palatino") || lower.contains("garamond") { return "Palatino" }
        if lower.contains("gill") { return "Gill Sans" }
        if lower.contains("avenir") { return "Avenir Next" }
        return "Arial"
    }

    private static func lineWidth(from ln: XMLElement?) -> CGFloat {
        guard let w = ln?.attribute(forName: "w")?.stringValue, let emu = Double(w) else { return 0 }
        return max(0, CGFloat(emu) / emuW * FoliosConstants.width)
    }

    // MARK: - Color

    private static func color(from node: XMLElement?, theme: ThemeColors) -> String? {
        guard let node else { return nil }
        if let srgb = find(node, localName: "srgbClr")?.attribute(forName: "val")?.stringValue
            ?? (local(node) == "srgbClr" ? node.attribute(forName: "val")?.stringValue : nil) {
            return "#" + srgb.lowercased()
        }
        if let scheme = find(node, localName: "schemeClr")?.attribute(forName: "val")?.stringValue
            ?? (local(node) == "schemeClr" ? node.attribute(forName: "val")?.stringValue : nil) {
            return theme.color(for: scheme)
        }
        return nil
    }

    // MARK: - XML utils

    private static func local(_ el: XMLNode) -> String {
        el.localName ?? el.name ?? ""
    }

    private static func elementChildren(_ el: XMLElement) -> [XMLElement] {
        (el.children ?? []).compactMap { $0 as? XMLElement }
    }

    private static func directChild(_ el: XMLElement, _ name: String) -> XMLElement? {
        elementChildren(el).first { local($0) == name }
    }

    private static func find(_ el: XMLElement?, localName: String) -> XMLElement? {
        guard let el else { return nil }
        if local(el) == localName { return el }
        for child in elementChildren(el) {
            if let found = find(child, localName: localName) { return found }
        }
        return nil
    }

    private static func findInProps(_ el: XMLElement, propNames: [String], childName: String) -> XMLElement? {
        for prop in propNames {
            if let props = directChild(el, prop), let child = find(props, localName: childName) {
                return child
            }
        }
        return find(el, localName: childName)
    }

    private static func allText(in el: XMLElement?) -> [String] {
        guard let el else { return [] }
        var out: [String] = []
        if local(el) == "t", let value = el.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
            out.append(value)
        }
        for child in elementChildren(el) { out.append(contentsOf: allText(in: child)) }
        return out
    }

    private static func resolve(target: String, base: URL, packageRoot: URL) -> URL? {
        if target.hasPrefix("/") {
            let url = packageRoot.appendingPathComponent(String(target.dropFirst())).standardizedFileURL
            return FileManager.default.fileExists(atPath: url.path) ? url : nil
        }
        let relative = URL(fileURLWithPath: target, relativeTo: base).standardizedFileURL
        if FileManager.default.fileExists(atPath: relative.path) { return relative }
        let alt = packageRoot.appendingPathComponent("ppt").appendingPathComponent(target).standardizedFileURL
        return FileManager.default.fileExists(atPath: alt.path) ? alt : nil
    }
}

private struct ThemeColors {
    var map: [String: String]
    static let empty = ThemeColors(map: [:])
    static let `default` = ThemeColors(map: [
        "dk1": "#000000", "lt1": "#ffffff", "dk2": "#1a1a1a", "lt2": "#f0f0f0",
        "accent1": "#1a73e8", "accent2": "#007054", "accent3": "#e37400",
        "accent4": "#a142f4", "accent5": "#d93025", "accent6": "#f9ab00",
        "hlink": "#1155cc", "folHlink": "#6611cc", "tx1": "#000000", "tx2": "#202124",
        "bg1": "#ffffff", "bg2": "#f0f0f0"
    ])

    static func load(from pkg: URL) -> ThemeColors {
        let themeURL = pkg.appendingPathComponent("ppt/theme/theme1.xml")
        guard let xml = try? XMLDocument(contentsOf: themeURL, options: []),
              let root = xml.rootElement() else { return .default }
        var map = ThemeColors.default.map
        // clrScheme srgb values
        if let scheme = findLocal(root, "clrScheme") {
            for child in (scheme.children ?? []).compactMap({ $0 as? XMLElement }) {
                let name = child.localName ?? ""
                if let srgb = findLocal(child, "srgbClr")?.attribute(forName: "val")?.stringValue {
                    map[name] = "#" + srgb.lowercased()
                } else if let sys = findLocal(child, "sysClr")?.attribute(forName: "lastClr")?.stringValue {
                    map[name] = "#" + sys.lowercased()
                }
            }
        }
        return ThemeColors(map: map)
    }

    func color(for scheme: String) -> String? {
        map[scheme] ?? ThemeColors.default.map[scheme]
    }

    private static func findLocal(_ el: XMLElement, _ name: String) -> XMLElement? {
        if el.localName == name { return el }
        for child in (el.children ?? []).compactMap({ $0 as? XMLElement }) {
            if let f = findLocal(child, name) { return f }
        }
        return nil
    }
}
