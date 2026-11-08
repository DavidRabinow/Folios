import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    static var foliosDeck: UTType {
        UTType(exportedAs: "app.folios.deck", conformingTo: .json)
    }
}

final class FoliosDocument: ReferenceFileDocument, ObservableObject {
    static var readableContentTypes: [UTType] { [PPTXImporter.powerpointType, .foliosDeck, .json] }
    static var writableContentTypes: [UTType] { [.foliosDeck] }

    @Published var deck: FoliosDeck
    @Published var activeSlideIndex: Int = 0
    @Published var selectedElementIDs: Set<String> = []
    @Published var zoomMode: ZoomMode = .fit
    @Published var showNotes: Bool = true
    @Published var showRulers: Bool = true
    @Published var isPresenting: Bool = false
    @Published var activeTool: EditorTool = .select
    /// Format painter: copy style from one object, click to apply on others.
    @Published var formatPaintStyle: FoliosElement? = nil
    /// Defaults used by the always-visible format toolbar when nothing is selected.
    @Published var defaultTextStyle: FoliosElement = .make(.text) {
        $0.text = ""
        $0.size = 36
        $0.font = "Arial"
        $0.color = "#202124"
        $0.fill = "#c9ddfc"
        $0.stroke = "#214b94"
        $0.strokeWidth = 0
    }

    /// Wired from the SwiftUI document environment so canvas edits can undo.
    weak var undoManager: UndoManager?

    enum ZoomMode: String, CaseIterable {
        case fit, percent50, percent75, percent100, percent150, percent200

        var label: String {
            switch self {
            case .fit: return "Fit"
            case .percent50: return "50%"
            case .percent75: return "75%"
            case .percent100: return "100%"
            case .percent150: return "150%"
            case .percent200: return "200%"
            }
        }

        var scale: CGFloat? {
            switch self {
            case .fit: return nil
            case .percent50: return 0.5
            case .percent75: return 0.75
            case .percent100: return 1
            case .percent150: return 1.5
            case .percent200: return 2
            }
        }
    }

    init(deck: FoliosDeck = FoliosDeck(version: 1, title: "Untitled presentation", slides: [FoliosDeck.layout("title")])) {
        self.deck = (try? FoliosCodec.normalize(deck))
            ?? FoliosDeck(version: 1, title: "Untitled presentation", slides: [FoliosDeck.layout("title")])
    }

    required init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        if configuration.contentType == PPTXImporter.powerpointType
            || configuration.contentType.identifier.contains("presentation")
            || PPTXImporter.looksLikePPTX(data) {
            self.deck = try PPTXImporter.importDeck(data: data)
        } else {
            self.deck = try FoliosCodec.decode(data)
        }
        // Always open at Fit so uploaded decks fill the canvas.
        self.zoomMode = .fit
        self.activeSlideIndex = 0
    }

    func snapshot(contentType: UTType) throws -> FoliosDeck {
        try FoliosCodec.normalize(deck)
    }

    func fileWrapper(snapshot: FoliosDeck, configuration: WriteConfiguration) throws -> FileWrapper {
        let data = try FoliosCodec.encode(snapshot)
        return .init(regularFileWithContents: data)
    }

    var activeSlide: FoliosSlide {
        get { deck.slides[safe: activeSlideIndex] ?? deck.slides[0] }
        set {
            guard deck.slides.indices.contains(activeSlideIndex) else { return }
            deck.slides[activeSlideIndex] = newValue
        }
    }

    func selectSlide(_ index: Int) {
        guard deck.slides.indices.contains(index) else { return }
        activeSlideIndex = index
        selectedElementIDs.removeAll()
    }

    func addSlide(layout name: String = "blank") {
        let slide = FoliosDeck.layout(name)
        let insertAt = min(activeSlideIndex + 1, deck.slides.count)
        deck.slides.insert(slide, at: insertAt)
        selectSlide(insertAt)
    }

    func duplicateSlide() {
        var copy = activeSlide
        copy.id = UUID().uuidString
        copy.elements = copy.elements.map {
            var e = $0; e.id = UUID().uuidString; return e
        }
        let insertAt = min(activeSlideIndex + 1, deck.slides.count)
        deck.slides.insert(copy, at: insertAt)
        selectSlide(insertAt)
    }

    func deleteSlide() {
        guard deck.slides.count > 1 else { return }
        deck.slides.remove(at: activeSlideIndex)
        selectSlide(min(activeSlideIndex, deck.slides.count - 1))
    }

    func moveSlide(from offsets: IndexSet, to destination: Int) {
        deck.slides.move(fromOffsets: offsets, toOffset: destination)
        if let first = offsets.first {
            let adjusted = first < destination ? destination - 1 : destination
            selectSlide(min(max(adjusted, 0), deck.slides.count - 1))
        }
    }

    func updateElement(_ id: String, registerUndo: Bool = true, mutate: (inout FoliosElement) -> Void) {
        guard let idx = activeSlide.elements.firstIndex(where: { $0.id == id }) else { return }
        let before = activeSlide.elements[idx]
        var slide = activeSlide
        mutate(&slide.elements[idx])
        let after = slide.elements[idx]
        guard before != after else { return }
        activeSlide = slide
        if registerUndo {
            undoManager?.registerUndo(withTarget: self) { doc in
                doc.replaceElement(before)
            }
            undoManager?.setActionName("Edit Object")
        }
        objectWillChange.send()
    }

    func replaceElement(_ element: FoliosElement) {
        guard let idx = activeSlide.elements.firstIndex(where: { $0.id == element.id }) else { return }
        let current = activeSlide.elements[idx]
        var slide = activeSlide
        slide.elements[idx] = element
        activeSlide = slide
        undoManager?.registerUndo(withTarget: self) { doc in
            doc.replaceElement(current)
        }
        objectWillChange.send()
    }

    /// Capture a move/resize gesture as one undo step.
    func registerGeometryUndo(previous: [String: CGRect]) {
        guard !previous.isEmpty else { return }
        let slideIndex = activeSlideIndex
        let snapshot = previous
        undoManager?.registerUndo(withTarget: self) { doc in
            guard doc.deck.slides.indices.contains(slideIndex) else { return }
            var restored: [String: CGRect] = [:]
            var slide = doc.deck.slides[slideIndex]
            for (id, frame) in snapshot {
                guard let idx = slide.elements.firstIndex(where: { $0.id == id }) else { continue }
                restored[id] = slide.elements[idx].frame
                slide.elements[idx].x = frame.origin.x
                slide.elements[idx].y = frame.origin.y
                slide.elements[idx].w = frame.size.width
                slide.elements[idx].h = frame.size.height
            }
            doc.deck.slides[slideIndex] = slide
            doc.registerGeometryUndo(previous: restored)
            doc.objectWillChange.send()
        }
        undoManager?.setActionName("Move")
    }

    func addElement(_ element: FoliosElement) {
        let slideIndex = activeSlideIndex
        var slide = activeSlide
        slide.elements.append(element)
        activeSlide = slide
        selectedElementIDs = [element.id]
        undoManager?.registerUndo(withTarget: self) { doc in
            guard doc.deck.slides.indices.contains(slideIndex) else { return }
            doc.deck.slides[slideIndex].elements.removeAll { $0.id == element.id }
            doc.selectedElementIDs.remove(element.id)
            doc.objectWillChange.send()
        }
        undoManager?.setActionName("Insert")
        objectWillChange.send()
    }

    func deleteSelected() {
        guard !selectedElementIDs.isEmpty else { return }
        let slideIndex = activeSlideIndex
        let removed = activeSlide.elements.filter { selectedElementIDs.contains($0.id) }
        var slide = activeSlide
        slide.elements.removeAll { selectedElementIDs.contains($0.id) }
        activeSlide = slide
        selectedElementIDs.removeAll()
        undoManager?.registerUndo(withTarget: self) { doc in
            guard doc.deck.slides.indices.contains(slideIndex) else { return }
            doc.deck.slides[slideIndex].elements.append(contentsOf: removed)
            doc.selectedElementIDs = Set(removed.map(\.id))
            doc.objectWillChange.send()
        }
        undoManager?.setActionName("Delete")
        objectWillChange.send()
    }

    var primarySelected: FoliosElement? {
        guard selectedElementIDs.count == 1,
              let id = selectedElementIDs.first else { return nil }
        return activeSlide.elements.first(where: { $0.id == id })
    }

    /// Style the toolbar edits: selected object, else the blank-slide defaults.
    var toolbarStyle: FoliosElement {
        primarySelected ?? defaultTextStyle
    }

    func applyFormatting(_ mutate: (inout FoliosElement) -> Void) {
        if selectedElementIDs.isEmpty {
            mutate(&defaultTextStyle)
            objectWillChange.send()
            return
        }
        for id in selectedElementIDs {
            updateElement(id, mutate: mutate)
        }
    }

    /// Snapshot of current toolbar defaults for a newly inserted text box / shape.
    func styleForNewElement(kind: ElementKind) -> (inout FoliosElement) -> Void {
        let style = defaultTextStyle
        return { el in
            el.font = style.font
            el.size = style.size
            el.bold = style.bold
            el.italic = style.italic
            el.underline = style.underline
            el.strike = style.strike
            el.color = style.color
            el.align = style.align
            el.leading = style.leading
            el.list = style.list
            if kind == .rect || kind == .ellipse {
                el.fill = style.fill
                el.stroke = style.stroke
                el.strokeWidth = style.strokeWidth
            }
            if kind == .line {
                el.stroke = style.stroke == "#214b94" ? "#202124" : style.stroke
                el.strokeWidth = max(2, style.strokeWidth)
            }
        }
    }

    func bumpFontSize(_ delta: CGFloat) {
        applyFormatting { $0.size = min(400, max(6, $0.size + delta)) }
    }

    func clearFormatting() {
        applyFormatting {
            $0.bold = false
            $0.italic = false
            $0.underline = false
            $0.strike = false
            $0.font = "Arial"
            $0.size = 36
            $0.color = "#202124"
            $0.align = .left
            $0.leading = 1.16
            $0.list = .none
        }
    }

    func cycleListStyle() {
        applyFormatting {
            switch $0.list {
            case .none: $0.list = .bullet
            case .bullet: $0.list = .number
            case .number: $0.list = .none
            }
        }
    }

    func captureFormatPaint() {
        formatPaintStyle = primarySelected
    }

    func applyFormatPaint(to id: String) {
        guard let style = formatPaintStyle else { return }
        updateElement(id) {
            $0.font = style.font
            $0.size = style.size
            $0.bold = style.bold
            $0.italic = style.italic
            $0.underline = style.underline
            $0.strike = style.strike
            $0.color = style.color
            $0.align = style.align
            $0.leading = style.leading
            $0.list = style.list
            $0.fill = style.fill
            $0.stroke = style.stroke
            $0.strokeWidth = style.strokeWidth
        }
    }

    func bringToFront() {
        guard !selectedElementIDs.isEmpty else { return }
        var slide = activeSlide
        let moving = slide.elements.filter { selectedElementIDs.contains($0.id) }
        slide.elements.removeAll { selectedElementIDs.contains($0.id) }
        slide.elements.append(contentsOf: moving)
        activeSlide = slide
    }

    func sendToBack() {
        guard !selectedElementIDs.isEmpty else { return }
        var slide = activeSlide
        let moving = slide.elements.filter { selectedElementIDs.contains($0.id) }
        slide.elements.removeAll { selectedElementIDs.contains($0.id) }
        slide.elements.insert(contentsOf: moving, at: 0)
        activeSlide = slide
    }

    func duplicateSelected() {
        guard !selectedElementIDs.isEmpty else { return }
        var slide = activeSlide
        var newIDs = Set<String>()
        let copies = slide.elements.filter { selectedElementIDs.contains($0.id) }.map { el -> FoliosElement in
            var copy = el
            copy.id = UUID().uuidString
            copy.x += 24
            copy.y += 24
            newIDs.insert(copy.id)
            return copy
        }
        slide.elements.append(contentsOf: copies)
        activeSlide = slide
        selectedElementIDs = newIDs
        objectWillChange.send()
    }

    func exportPDF(to url: URL) throws {
        try PDFExport.write(deck: deck, to: url)
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
