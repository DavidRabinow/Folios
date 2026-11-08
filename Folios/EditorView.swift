import SwiftUI
import UniformTypeIdentifiers
import AppKit

struct EditorView: View {
    @ObservedObject var document: FoliosDocument
    @Environment(\.undoManager) private var undoManager
    @State private var exportError: String?
    @State private var printError: String?
    @State private var showBackgroundPicker = false

    var body: some View {
        VStack(spacing: 0) {
            titleBar
            slidesToolbar
            Rectangle().fill(SlidesChrome.line).frame(height: 1)
            HStack(spacing: 0) {
                filmstrip
                    .frame(width: 176)
                Rectangle().fill(SlidesChrome.line).frame(width: 1)
                VStack(spacing: 0) {
                    canvasStage
                    if document.showNotes {
                        Rectangle().fill(SlidesChrome.line).frame(height: 1)
                        notesPane
                            .frame(height: 96)
                    }
                }
            }
        }
        .background(Color.white)
        .preferredColorScheme(.light)
        .navigationTitle(document.deck.title)
        .onAppear {
            document.undoManager = undoManager
            document.zoomMode = .fit
        }
        .background(UndoBinder(document: document, undoManager: undoManager))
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
        .alert("Print failed", isPresented: Binding(
            get: { printError != nil },
            set: { if !$0 { printError = nil } }
        )) {
            Button("OK", role: .cancel) { printError = nil }
        } message: {
            Text(printError ?? "")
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
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.bringFront"))) { _ in
            document.bringToFront()
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.sendBack"))) { _ in
            document.sendToBack()
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.duplicateObjects"))) { _ in
            document.duplicateSelected()
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.formatBold"))) { _ in
            document.applyFormatting { $0.bold.toggle() }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.formatItalic"))) { _ in
            document.applyFormatting { $0.italic.toggle() }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.formatUnderline"))) { _ in
            document.applyFormatting { $0.underline.toggle() }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.toggleRulers"))) { _ in
            document.showRulers.toggle()
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.toggleNotes"))) { _ in
            document.showNotes.toggle()
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.zoomFit"))) { _ in
            document.zoomMode = .fit
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.exportPDF"))) { _ in
            exportPDF()
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.print"))) { _ in
            printDeck()
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("folios.clearFormatting"))) { _ in
            document.clearFormatting()
        }
    }

    // MARK: - Title bar (Slides-like)

    private var titleBar: some View {
        HStack(spacing: 10) {
            Button {
                if let app = AppDelegate.shared {
                    app.goHome()
                } else {
                    NotificationCenter.default.post(name: .foliosShowWelcome, object: nil)
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "house.fill")
                        .font(.system(size: 12, weight: .semibold))
                    Text("Home")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(SlidesChrome.ink)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(Capsule().fill(Color.white))
                .overlay(Capsule().stroke(SlidesChrome.line, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Save and return to Home")

            TextField("Untitled presentation", text: $document.deck.title)
                .textFieldStyle(.plain)
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(SlidesChrome.ink)
                .frame(maxWidth: 360, alignment: .leading)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(Color.clear)
                )

            Text("Saved on this Mac")
                .font(.system(size: 11))
                .foregroundStyle(SlidesChrome.mute)

            Spacer()

            HStack(spacing: 0) {
                Button("Slideshow") { document.isPresenting = true }
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(SlidesChrome.ink)
                    .padding(.horizontal, 15)
                    .frame(height: 36)

                Rectangle().fill(SlidesChrome.presentBorder).frame(width: 1, height: 36)

                Menu {
                    Button("Present from beginning") {
                        document.selectSlide(0)
                        document.isPresenting = true
                    }
                    Button("Present from current slide") {
                        document.isPresenting = true
                    }
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .frame(width: 28, height: 36)
                        .foregroundStyle(SlidesChrome.ink)
                }
                .menuStyle(.borderlessButton)
            }
            .overlay(
                Capsule().stroke(SlidesChrome.presentBorder, lineWidth: 1)
            )
            .clipShape(Capsule())
            .keyboardShortcut("p", modifiers: [.command, .shift])

            Button("Export") { exportPDF() }
                .buttonStyle(.plain)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(SlidesChrome.primaryInk)
                .padding(.horizontal, 15)
                .frame(height: 36)
                .background(Capsule().fill(SlidesChrome.softBlue))
                .keyboardShortcut("e", modifiers: [.command, .shift])
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background(Color.white)
    }

    // MARK: - Dense toolbar (Google Slides order)

    private var slidesToolbar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                chromeIcon("Undo", systemImage: "arrow.uturn.backward") { undoManager?.undo() }
                chromeIcon("Redo", systemImage: "arrow.uturn.forward") { undoManager?.redo() }
                chromeIcon("Print", systemImage: "printer") { printDeck() }
                chromeIcon(
                    "Paint format",
                    systemImage: "paintbrush.pointed",
                    isOn: document.formatPaintStyle != nil
                ) {
                    if document.formatPaintStyle != nil {
                        document.formatPaintStyle = nil
                    } else {
                        document.captureFormatPaint()
                    }
                }
                zoomCluster
                toolSep

                toolIcon("Select", systemImage: "cursorarrow", tool: .select) {
                    document.activeTool = .select
                }
                toolIcon("Text box", systemImage: "character.textbox", tool: .text, action: insertText)
                toolIcon("Image", systemImage: "photo", tool: .image, action: pickImage)
                Menu {
                    Button("Rectangle") { insertShape(.rect) }
                    Button("Ellipse") { insertShape(.ellipse) }
                } label: {
                    toolbarGlyph("square.on.circle", on: document.activeTool == .shape)
                }
                .menuStyle(.borderlessButton)
                .help("Shape")
                toolIcon("Line", systemImage: "line.diagonal", tool: .line) { insertShape(.line) }
                toolSep

                labeledTool("Background") { showBackgroundPicker = true }
                Menu {
                    Button("Blank") { applyLayout("blank") }
                    Button("Title slide") { applyLayout("title") }
                    Button("Title and body") { applyLayout("body") }
                    Button("Two columns") { applyLayout("two") }
                } label: {
                    Text("Layout")
                        .font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 8)
                        .frame(height: 31)
                }
                .menuStyle(.borderlessButton)
                .help("Layout")

                // Always show format controls (blank slide + selection) — Google Slides style.
                toolSep
                shapeStyleCluster(document.toolbarStyle)
                toolSep
                textFormatCluster(document.toolbarStyle)

                Spacer(minLength: 8)

                Button {
                    document.showNotes.toggle()
                } label: {
                    Text("Notes")
                        .font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 8)
                        .frame(height: 28)
                        .foregroundStyle(document.showNotes ? SlidesChrome.toolOnInk : SlidesChrome.ink)
                        .background(
                            RoundedRectangle(cornerRadius: 5)
                                .fill(document.showNotes ? SlidesChrome.toolOn : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
        }
        .frame(minHeight: 42)
        .background(SlidesChrome.toolbar)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .background(Color.white)
        .popover(isPresented: $showBackgroundPicker) {
            backgroundPicker
        }
    }

    private var zoomCluster: some View {
        HStack(spacing: 1) {
            Button { bumpZoom(-1) } label: {
                Image(systemName: "minus").font(.system(size: 11, weight: .semibold)).frame(width: 26, height: 28)
            }
            .buttonStyle(.plain)
            .help("Zoom out")

            Picker("", selection: $document.zoomMode) {
                ForEach(FoliosDocument.ZoomMode.allCases, id: \.self) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(width: 68)

            Button { bumpZoom(1) } label: {
                Image(systemName: "plus").font(.system(size: 11, weight: .semibold)).frame(width: 26, height: 28)
            }
            .buttonStyle(.plain)
            .help("Zoom in")
        }
    }

    @ViewBuilder
    private func shapeStyleCluster(_ selected: FoliosElement) -> some View {
        ColorSwatchButton(
            kind: .fill,
            hex: Binding(
                get: { selected.fill },
                set: { hex in document.applyFormatting { $0.fill = hex } }
            )
        )
        ColorSwatchButton(
            kind: .border,
            hex: Binding(
                get: { selected.stroke },
                set: { hex in
                    document.applyFormatting {
                        $0.stroke = hex
                        if $0.strokeWidth < 1 { $0.strokeWidth = 1 }
                    }
                }
            )
        )
        Menu {
            ForEach([0, 1, 2, 3, 4, 6, 8], id: \.self) { w in
                Button(w == 0 ? "No border" : "\(w) pt") {
                    document.applyFormatting { $0.strokeWidth = CGFloat(w) }
                }
            }
        } label: {
            Image(systemName: "lineweight")
                .font(.system(size: 13, weight: .medium))
                .frame(width: 28, height: 28)
        }
        .menuStyle(.borderlessButton)
        .help("Border weight")
    }

    @ViewBuilder
    private func textFormatCluster(_ selected: FoliosElement) -> some View {
        Picker("", selection: Binding(
            get: { selected.font },
            set: { font in document.applyFormatting { $0.font = font } }
        )) {
            ForEach(FoliosConstants.fonts, id: \.self) { Text($0).tag($0) }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .frame(width: 110)

        HStack(spacing: 0) {
            Button { document.bumpFontSize(-2) } label: {
                Image(systemName: "minus").font(.system(size: 10, weight: .bold)).frame(width: 22, height: 28)
            }
            .buttonStyle(.plain)
            .help("Decrease font size")

            Text("\(Int(selected.size))")
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .frame(minWidth: 28)
                .padding(.horizontal, 2)

            Button { document.bumpFontSize(2) } label: {
                Image(systemName: "plus").font(.system(size: 10, weight: .bold)).frame(width: 22, height: 28)
            }
            .buttonStyle(.plain)
            .help("Increase font size")
        }
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(SlidesChrome.line))

        formatToggle("bold", isOn: selected.bold) {
            document.applyFormatting { $0.bold.toggle() }
        }
        formatToggle("italic", isOn: selected.italic) {
            document.applyFormatting { $0.italic.toggle() }
        }
        formatToggle("underline", isOn: selected.underline) {
            document.applyFormatting { $0.underline.toggle() }
        }

        ColorSwatchButton(
            kind: .text,
            hex: Binding(
                get: { selected.color },
                set: { hex in document.applyFormatting { $0.color = hex } }
            )
        )

        toolSep

        formatToggle("text.alignleft", isOn: selected.align == .left) {
            document.applyFormatting { $0.align = .left }
        }
        formatToggle("text.aligncenter", isOn: selected.align == .center) {
            document.applyFormatting { $0.align = .center }
        }
        formatToggle("text.alignright", isOn: selected.align == .right) {
            document.applyFormatting { $0.align = .right }
        }
        formatToggle("text.justify", isOn: selected.align == .justify) {
            document.applyFormatting { $0.align = .justify }
        }

        Menu {
            Button("Single") { document.applyFormatting { $0.leading = 1.0 } }
            Button("1.15") { document.applyFormatting { $0.leading = 1.15 } }
            Button("1.5") { document.applyFormatting { $0.leading = 1.5 } }
            Button("Double") { document.applyFormatting { $0.leading = 2.0 } }
        } label: {
            Image(systemName: "arrow.up.and.down.text.horizontal")
                .font(.system(size: 12, weight: .medium))
                .frame(width: 28, height: 28)
        }
        .menuStyle(.borderlessButton)
        .help("Line spacing")

        formatToggle("list.bullet", isOn: selected.list == .bullet) {
            document.applyFormatting { $0.list = $0.list == .bullet ? .none : .bullet }
        }
        formatToggle("list.number", isOn: selected.list == .number) {
            document.applyFormatting { $0.list = $0.list == .number ? .none : .number }
        }

        chromeIcon("Clear formatting", systemImage: "eraser") {
            document.clearFormatting()
        }
    }

    private var backgroundPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Background").font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(28), spacing: 6), count: 7), spacing: 6) {
                ForEach(["#ffffff", "#000000", "#f8f9fa", "#202124", "#1a73e8", "#0b8043", "#e37400",
                         "#d93025", "#a142f4", "#f6ae2d", "#e8eaed", "#3949ab", "#00897b", "#c2185b"], id: \.self) { hex in
                    Button {
                        var slide = document.activeSlide
                        slide.background = hex
                        document.activeSlide = slide
                        showBackgroundPicker = false
                    } label: {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color(nsColor: NSColor(hex: hex) ?? .white))
                            .frame(width: 28, height: 28)
                            .overlay(RoundedRectangle(cornerRadius: 3).stroke(SlidesChrome.line))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .frame(width: 240)
    }

    private var toolSep: some View {
        Rectangle()
            .fill(Color(red: 0.831, green: 0.855, blue: 0.894))
            .frame(width: 1, height: 22)
            .padding(.horizontal, 4)
    }

    private func toolIcon(_ title: String, systemImage: String, tool: EditorTool, action: @escaping () -> Void) -> some View {
        let on = document.activeTool == tool
        return Button {
            document.activeTool = tool
            if tool != .select { action() }
        } label: {
            toolbarGlyph(systemImage, on: on)
        }
        .buttonStyle(.plain)
        .help(title)
    }

    private func labeledTool(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 9)
                .frame(height: 31)
                .foregroundStyle(SlidesChrome.ink)
        }
        .buttonStyle(.plain)
        .help(title)
    }

    private func formatToggle(_ systemImage: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 28, height: 28)
                .foregroundStyle(isOn ? SlidesChrome.toolOnInk : SlidesChrome.ink)
                .background(RoundedRectangle(cornerRadius: 5).fill(isOn ? SlidesChrome.toolOn : Color.clear))
        }
        .buttonStyle(.plain)
    }

    private func chromeIcon(_ title: String, systemImage: String, isOn: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .regular))
                .frame(width: 28, height: 28)
                .foregroundStyle(isOn ? SlidesChrome.toolOnInk : SlidesChrome.ink)
                .background(RoundedRectangle(cornerRadius: 5).fill(isOn ? SlidesChrome.toolOn : Color.clear))
        }
        .buttonStyle(.plain)
        .help(title)
    }

    private func toolbarGlyph(_ systemImage: String, on: Bool) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 14, weight: .regular))
            .frame(width: 31, height: 31)
            .foregroundStyle(on ? SlidesChrome.toolOnInk : SlidesChrome.ink)
            .background(RoundedRectangle(cornerRadius: 5).fill(on ? SlidesChrome.toolOn : Color.clear))
    }

    // MARK: - Filmstrip

    private var filmstrip: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Slides")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color(red: 0.235, green: 0.251, blue: 0.263))
                Spacer()
                Menu {
                    Button("Blank") { document.addSlide(layout: "blank") }
                    Button("Title") { document.addSlide(layout: "title") }
                    Button("Title and body") { document.addSlide(layout: "body") }
                    Button("Two columns") { document.addSlide(layout: "two") }
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .medium))
                        .frame(width: 27, height: 27)
                }
                .menuStyle(.borderlessButton)
                .help("New slide")
            }
            .padding(.horizontal, 14)
            .frame(height: 40)

            ScrollView {
                LazyVStack(spacing: 3) {
                    ForEach(Array(document.deck.slides.enumerated()), id: \.element.id) { index, slide in
                        filmRow(index: index, slide: slide)
                    }
                }
                .padding(.horizontal, 7)
                .padding(.bottom, 10)
            }

            HStack {
                Text("\(document.deck.slides.count) slides")
                    .font(.system(size: 11))
                    .foregroundStyle(Color(red: 0.408, green: 0.455, blue: 0.525))
                Spacer()
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .overlay(alignment: .top) {
                Rectangle().fill(SlidesChrome.line).frame(height: 1)
            }
        }
        .background(SlidesChrome.film)
    }

    private func filmRow(index: Int, slide: FoliosSlide) -> some View {
        let current = index == document.activeSlideIndex
        return Button {
            document.selectSlide(index)
        } label: {
            HStack(alignment: .top, spacing: 4) {
                Text("\(index + 1)")
                    .font(.system(size: 11))
                    .foregroundStyle(current ? SlidesChrome.toolOnInk : Color(red: 0.349, green: 0.396, blue: 0.475))
                    .frame(width: 19, alignment: .trailing)
                    .padding(.top, 6)
                Image(nsImage: thumb(for: slide))
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(current ? SlidesChrome.blue : Color(red: 0.780, green: 0.812, blue: 0.851), lineWidth: current ? 2 : 1)
                    )
                    .shadow(color: .black.opacity(0.08), radius: 1.5, y: 1)
            }
            .padding(.vertical, 7)
            .padding(.horizontal, 6)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(current ? Color(red: 0.906, green: 0.941, blue: 1.0) : Color.clear)
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Duplicate") {
                document.selectSlide(index)
                document.duplicateSlide()
            }
            Button("Delete", role: .destructive) {
                document.selectSlide(index)
                document.deleteSlide()
            }
        }
    }

    // MARK: - Canvas + rulers

    private var canvasStage: some View {
        ZStack {
            SlidesChrome.workspace
            if document.showRulers {
                RulerStage {
                    SlideCanvasView(document: document)
                }
            } else {
                SlideCanvasView(document: document)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var notesPane: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Click to add speaker notes")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color(red: 0.325, green: 0.384, blue: 0.467))
            TextEditor(text: Binding(
                get: { document.activeSlide.notes },
                set: { notes in
                    var slide = document.activeSlide
                    slide.notes = notes
                    document.activeSlide = slide
                }
            ))
            .font(.system(size: 13))
            .scrollContentBackground(.hidden)
        }
        .padding(.horizontal, 17)
        .padding(.top, 11)
        .padding(.bottom, 7)
        .background(Color.white)
    }

    // MARK: - Actions

    private func thumb(for slide: FoliosSlide) -> NSImage {
        let pointSize = CGSize(width: 168, height: 94)
        let scale = NSScreen.main?.backingScaleFactor ?? 2
        return RenderCache.thumbnail(
            slideID: slide.id,
            revision: slide.contentToken,
            size: pointSize,
            scale: scale
        ) {
            SlideRenderer.image(of: slide, size: pointSize, scale: scale)
        }
    }

    private func insertText() {
        document.activeTool = .text
        let style = document.styleForNewElement(kind: .text)
        document.addElement(.make(.text, x: 160, y: 200, w: 480, h: 120) {
            style(&$0)
            $0.text = "Click to edit text"
            if $0.size < 24 { $0.size = 36 }
        })
        document.activeTool = .select
    }

    private func insertShape(_ kind: ElementKind) {
        document.activeTool = kind == .line ? .line : .shape
        let style = document.styleForNewElement(kind: kind)
        document.addElement(.make(kind, x: 200, y: 180, w: 280, h: 160) {
            style(&$0)
            if kind == .line {
                $0.h = 8
                $0.strokeWidth = max(3, $0.strokeWidth)
            }
        })
        document.activeTool = .select
    }

    private func pickImage() {
        document.activeTool = .image
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .webP, .gif]
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        defer { document.activeTool = .select }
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

    private func applyLayout(_ name: String) {
        let layout = FoliosDeck.layout(name)
        var slide = document.activeSlide
        slide.elements = layout.elements
        document.activeSlide = slide
    }

    private func bumpZoom(_ direction: Int) {
        let order = FoliosDocument.ZoomMode.allCases
        guard let idx = order.firstIndex(of: document.zoomMode) else { return }
        let next = idx + direction
        guard order.indices.contains(next) else { return }
        document.zoomMode = order[next]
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

    private func printDeck() {
        do {
            try PrintExport.printDeck(document.deck, title: document.deck.title)
        } catch {
            printError = error.localizedDescription
        }
    }
}

// MARK: - Rulers

private struct RulerStage<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        GeometryReader { geo in
            let ruler: CGFloat = 18
            ZStack(alignment: .topLeading) {
                content
                    .padding(.leading, ruler)
                    .padding(.top, ruler)

                // Horizontal ruler
                Canvas { ctx, size in
                    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.980, green: 0.984, blue: 0.992)))
                    var path = Path()
                    let step = max(40.0, (size.width - ruler) / 16)
                    for i in 0..<20 {
                        let x = ruler + CGFloat(i) * step
                        path.move(to: CGPoint(x: x, y: size.height - 4))
                        path.addLine(to: CGPoint(x: x, y: size.height))
                    }
                    ctx.stroke(path, with: .color(Color(red: 0.780, green: 0.820, blue: 0.875)), lineWidth: 1)
                }
                .frame(height: ruler)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(SlidesChrome.line).frame(height: 1)
                }

                // Vertical ruler
                Canvas { ctx, size in
                    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.980, green: 0.984, blue: 0.992)))
                    var path = Path()
                    let step = max(40.0, (size.height - ruler) / 9)
                    for i in 0..<12 {
                        let y = ruler + CGFloat(i) * step
                        path.move(to: CGPoint(x: size.width - 4, y: y))
                        path.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    ctx.stroke(path, with: .color(Color(red: 0.780, green: 0.820, blue: 0.875)), lineWidth: 1)
                }
                .frame(width: ruler)
                .overlay(alignment: .trailing) {
                    Rectangle().fill(SlidesChrome.line).frame(width: 1)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

private struct UndoBinder: View {
    let document: FoliosDocument
    let undoManager: UndoManager?

    var body: some View {
        Color.clear
            .onAppear { document.undoManager = undoManager }
            .onChange(of: document.activeSlideIndex) { _ in
                document.undoManager = undoManager
            }
    }
}

private extension Color {
    func toHex() -> String? {
        let ns = NSColor(self)
        guard let rgb = ns.usingColorSpace(.sRGB) else { return nil }
        let r = Int(round(rgb.redComponent * 255))
        let g = Int(round(rgb.greenComponent * 255))
        let b = Int(round(rgb.blueComponent * 255))
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}

