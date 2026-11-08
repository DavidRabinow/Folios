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
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                TextField("Presentation title", text: $document.deck.title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 17, weight: .medium))
                    .frame(maxWidth: 320)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.25)))

                Spacer()

                HStack(spacing: 0) {
                    Button("Slideshow") { document.isPresenting = true }
                        .buttonStyle(.plain)
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                    Divider().frame(height: 18)
                    Button {
                        document.isPresenting = true
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                    .help("Present from current slide")
                }
                .background(
                    Capsule().stroke(Color.secondary.opacity(0.35), lineWidth: 1)
                )
                .keyboardShortcut("p", modifiers: [.command, .shift])

                Button("Export PDF") { exportPDF() }
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color(red: 0.067, green: 0.157, blue: 0.298))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color(red: 0.827, green: 0.890, blue: 0.992)))
                    .keyboardShortcut("e", modifiers: [.command, .shift])
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 8)

            HStack(spacing: 6) {
                toolButton("Text", systemImage: "character.textbox", action: insertText)
                toolButton("Shape", systemImage: "rectangle") { insertShape(.rect) }
                toolButton("Ellipse", systemImage: "oval") { insertShape(.ellipse) }
                toolButton("Line", systemImage: "line.diagonal") { insertShape(.line) }
                toolButton("Image", systemImage: "photo", action: pickImage)

                Spacer()

                Picker("Zoom", selection: $document.zoomMode) {
                    ForEach(FoliosDocument.ZoomMode.allCases, id: \.self) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
                .pickerStyle(.menu)
                .frame(width: 90)

                Toggle("Notes", isOn: $document.showNotes)
                    .toggleStyle(.checkbox)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color(red: 0.929, green: 0.949, blue: 0.980))
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
        }
        .background(Color.white)
        .preferredColorScheme(.light)
    }

    private func toolButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .labelStyle(.iconOnly)
                .frame(width: 30, height: 30)
        }
        .buttonStyle(.plain)
        .help(title)
        .background(RoundedRectangle(cornerRadius: 6).fill(Color.clear))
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
                        Image(nsImage: thumb(for: slide))
                            .resizable()
                            .aspectRatio(16 / 9, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .overlay(
                                RoundedRectangle(cornerRadius: 4)
                                    .stroke(index == document.activeSlideIndex ? Color(red: 0.102, green: 0.451, blue: 0.910) : Color.secondary.opacity(0.25), lineWidth: index == document.activeSlideIndex ? 2 : 1)
                            )
                            .shadow(color: .black.opacity(0.06), radius: 2, y: 1)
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
        .background(Color(red: 0.980, green: 0.984, blue: 0.988))
    }

    private func thumb(for slide: FoliosSlide) -> NSImage {
        let size = CGSize(width: 168, height: 94)
        return RenderCache.thumbnail(slideID: slide.id, revision: slide.contentToken, size: size) {
            SlideRenderer.image(of: slide, size: size)
        }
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
