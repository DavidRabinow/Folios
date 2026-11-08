import SwiftUI
import UniformTypeIdentifiers
import AppKit

struct EditorView: View {
    @ObservedObject var document: FoliosDocument
    @Environment(\.undoManager) private var undoManager
    @State private var exportError: String?

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            HSplitView {
                filmstrip
                    .frame(minWidth: 168, idealWidth: 190, maxWidth: 240)
                VStack(spacing: 0) {
                    SlideCanvasView(document: document)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    if document.showNotes {
                        Divider()
                        notesPane
                            .frame(height: 110)
                    }
                }
            }
        }
        .navigationTitle(document.deck.title)
        .sheet(isPresented: $document.isPresenting) {
            PresentationView(document: document)
        }
        .alert("Export failed", isPresented: Binding(
            get: { exportError != nil },
            set: { if !$0 { exportError = nil } }
        )) {
            Button("OK", role: .cancel) { exportError = nil }
        } message: {
            Text(exportError ?? "")
        }
        .focusable()
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.newBlankSlide"))) { _ in
            document.addSlide(layout: "blank")
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.duplicateSlide"))) { _ in
            document.duplicateSlide()
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.deleteSlide"))) { _ in
            document.deleteSlide()
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.presentFromStart"))) { _ in
            document.selectSlide(0)
            document.isPresenting = true
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.insertText"))) { _ in
            insertText()
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.insertRect"))) { _ in
            insertShape(.rect)
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.insertEllipse"))) { _ in
            insertShape(.ellipse)
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.insertLine"))) { _ in
            insertShape(.line)
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.insertImage"))) { _ in
            pickImage()
        }
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            TextField("Presentation title", text: $document.deck.title)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 280)

            Divider().frame(height: 20)

            Button { insertText() } label: { Label("Text", systemImage: "character.textbox") }
            Button { insertShape(.rect) } label: { Label("Shape", systemImage: "rectangle") }
            Button { insertShape(.ellipse) } label: { Label("Ellipse", systemImage: "oval") }
            Button { insertShape(.line) } label: { Label("Line", systemImage: "line.diagonal") }
            Button { pickImage() } label: { Label("Image", systemImage: "photo") }

            Spacer()

            Picker("Zoom", selection: $document.zoomMode) {
                ForEach(FoliosDocument.ZoomMode.allCases, id: \.self) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.menu)
            .frame(width: 100)

            Toggle("Notes", isOn: $document.showNotes)
                .toggleStyle(.checkbox)

            Button("Slideshow") { document.isPresenting = true }
                .keyboardShortcut("p", modifiers: [.command, .shift])

            Button("Export PDF") { exportPDF() }
                .keyboardShortcut("e", modifiers: [.command, .shift])
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var filmstrip: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Slides").font(.headline)
                Spacer()
                Menu {
                    Button("Blank") { document.addSlide(layout: "blank") }
                    Button("Title") { document.addSlide(layout: "title") }
                    Button("Title and body") { document.addSlide(layout: "body") }
                    Button("Two columns") { document.addSlide(layout: "two") }
                } label: {
                    Image(systemName: "plus")
                }
                .menuStyle(.borderlessButton)
                .help("New slide")
            }
            .padding(10)

            List(selection: Binding(
                get: { document.activeSlideIndex },
                set: { document.selectSlide($0) }
            )) {
                ForEach(Array(document.deck.slides.enumerated()), id: \.element.id) { index, slide in
                    HStack(alignment: .top, spacing: 8) {
                        Text("\(index + 1)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 16, alignment: .trailing)
                        Image(nsImage: SlideRenderer.image(of: slide, size: CGSize(width: 140, height: 79)))
                            .resizable()
                            .aspectRatio(16 / 9, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .overlay(
                                RoundedRectangle(cornerRadius: 4)
                                    .stroke(index == document.activeSlideIndex ? Color.accentColor : Color.secondary.opacity(0.25), lineWidth: index == document.activeSlideIndex ? 2 : 1)
                            )
                    }
                    .tag(index)
                    .padding(.vertical, 2)
                    .contextMenu {
                        Button("Duplicate") { document.duplicateSlide() }
                        Button("Delete", role: .destructive) { document.deleteSlide() }
                    }
                }
                .onMove(perform: document.moveSlide)
            }
            .listStyle(.sidebar)

            Text("\(document.deck.slides.count) slides")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(10)
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var notesPane: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Speaker notes").font(.caption).foregroundStyle(.secondary)
            TextEditor(text: Binding(
                get: { document.activeSlide.notes },
                set: { notes in
                    var slide = document.activeSlide
                    slide.notes = notes
                    document.activeSlide = slide
                }
            ))
            .font(.body)
        }
        .padding(10)
        .background(Color(nsColor: .textBackgroundColor))
    }

    private func insertText() {
        document.addElement(.make(.text, x: 160, y: 200, w: 480, h: 120) {
            $0.text = "Click to edit text"
            $0.size = 40
        })
    }

    private func insertShape(_ kind: ElementKind) {
        document.addElement(.make(kind, x: 200, y: 180, w: 280, h: 160) {
            if kind == .line {
                $0.h = 8
                $0.strokeWidth = 3
                $0.stroke = "#202124"
            }
        })
    }

    private func pickImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .webP, .gif]
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url, let data = try? Data(contentsOf: url) else { return }
        let mime: String
        switch url.pathExtension.lowercased() {
        case "png": mime = "image/png"
        case "jpg", "jpeg": mime = "image/jpeg"
        case "webp": mime = "image/webp"
        case "gif": mime = "image/gif"
        default: mime = "image/png"
        }
        let src = "data:\(mime);base64," + data.base64EncodedString()
        guard FoliosCodec.isAllowedImage(src) else { return }
        document.addElement(.make(.image, x: 180, y: 120, w: 480, h: 320) { $0.src = src })
    }

    private func exportPDF() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = "\(document.deck.title).pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try document.exportPDF(to: url)
        } catch {
            exportError = error.localizedDescription
        }
    }
}
