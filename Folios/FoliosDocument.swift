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

    func updateElement(_ id: String, mutate: (inout FoliosElement) -> Void) {
        guard let idx = activeSlide.elements.firstIndex(where: { $0.id == id }) else { return }
        var slide = activeSlide
        mutate(&slide.elements[idx])
        activeSlide = slide
    }

    func addElement(_ element: FoliosElement) {
        var slide = activeSlide
        slide.elements.append(element)
        activeSlide = slide
        selectedElementIDs = [element.id]
    }

    func deleteSelected() {
        var slide = activeSlide
        slide.elements.removeAll { selectedElementIDs.contains($0.id) }
        activeSlide = slide
        selectedElementIDs.removeAll()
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
