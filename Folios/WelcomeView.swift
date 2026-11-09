import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct WelcomeView: View {
    var onOpenDocument: () -> Void = {}
    @State private var library: [FoliosLibrary.Entry] = []
    @State private var importError: String?
    @State private var isImporting = false
    @State private var dropTargeted = false

    private let templateColumns = [GridItem(.adaptive(minimum: 200, maximum: 240), spacing: 18)]
    private let recentColumns = [GridItem(.adaptive(minimum: 200, maximum: 240), spacing: 18)]

    private var brandIcon: NSImage {
        if let named = NSImage(named: "AppIcon"), named.size.width > 0 { return named }
        if let app = NSApp.applicationIconImage, app.size.width > 0 { return app }
        return NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    openDropZone
                    templatesSection
                    recentSection
                }
                .padding(.horizontal, 40)
                .padding(.vertical, 28)
                .frame(maxWidth: 1120)
                .frame(maxWidth: .infinity)
            }
            .background(SlidesChrome.workspace)
        }
        .frame(minWidth: 980, minHeight: 680)
        .preferredColorScheme(.light)
        .alert("Couldn’t open presentation", isPresented: Binding(
            get: { importError != nil },
            set: { if !$0 { importError = nil } }
        )) {
            Button("OK", role: .cancel) { importError = nil }
        } message: {
            Text(importError ?? "")
        }
        .overlay {
            if isImporting {
                ZStack {
                    Color.black.opacity(0.18)
                    ProgressView("Opening PowerPoint…")
                        .padding(24)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
        .onAppear(perform: refreshLibrary)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshLibrary()
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 14) {
            HStack(spacing: 12) {
                Image(nsImage: brandIcon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 40, height: 40)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
                VStack(alignment: .leading, spacing: 1) {
                    Text("PresentDeck")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(SlidesChrome.ink)
                    Text("Local Google Slides for Mac")
                        .font(.system(size: 11))
                        .foregroundStyle(SlidesChrome.mute)
                }
            }

            Spacer()

            Button(action: openExisting) {
                Label("Open PowerPoint", systemImage: "folder")
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
            .background(Capsule().fill(Color.white))
            .overlay(Capsule().stroke(SlidesChrome.line, lineWidth: 1))
            .keyboardShortcut("o", modifiers: .command)

            Button(action: newBlank) {
                Label("New presentation", systemImage: "plus")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(SlidesChrome.primaryInk)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
            .background(Capsule().fill(SlidesChrome.softBlue))
            .keyboardShortcut("n", modifiers: .command)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 14)
        .background(Color.white)
        .overlay(alignment: .bottom) {
            Rectangle().fill(SlidesChrome.line).frame(height: 1)
        }
    }

    // MARK: - Big open / drop zone

    private var openDropZone: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Open a presentation")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(SlidesChrome.ink)

            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(dropTargeted ? SlidesChrome.softBlue.opacity(0.55) : Color.white)
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        dropTargeted ? SlidesChrome.blue : SlidesChrome.line,
                        style: StrokeStyle(lineWidth: dropTargeted ? 2 : 1.5, dash: dropTargeted ? [] : [7, 5])
                    )

                VStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(SlidesChrome.softBlue)
                            .frame(width: 64, height: 64)
                        Image(systemName: "arrow.up.doc.fill")
                            .font(.system(size: 26, weight: .medium))
                            .foregroundStyle(SlidesChrome.blue)
                    }
                    Text("Drop a .pptx file here")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(SlidesChrome.ink)
                    Text("or open from Finder — works fully offline")
                        .font(.system(size: 13))
                        .foregroundStyle(SlidesChrome.mute)

                    HStack(spacing: 12) {
                        Button(action: openExisting) {
                            Text("Choose PowerPoint…")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 22)
                                .padding(.vertical, 12)
                                .background(Capsule().fill(SlidesChrome.blue))
                        }
                        .buttonStyle(.plain)

                        Button(action: newBlank) {
                            Text("Start blank")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(SlidesChrome.primaryInk)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)
                                .background(Capsule().fill(SlidesChrome.softBlue))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 4)
                }
                .padding(28)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 220)
            .onDrop(of: [.fileURL], isTargeted: $dropTargeted) { providers in
                handleDrop(providers)
            }
        }
    }

    // MARK: - Templates

    private var templatesSection: some View {
        VStack(alignment: .leading, spacing: 28) {
            templateGroup(
                title: "Made by PresentDeck · public demos",
                caption: "Real decks you can open, edit, and present offline.",
                templates: DemoDecks.publicDemos
            )
            templateGroup(
                title: "Start blank",
                caption: "Simple starters for a new deck.",
                templates: DemoDecks.starters
            )
        }
    }

    private func templateGroup(title: String, caption: String, templates: [DemoDecks.Template]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(SlidesChrome.ink)
            Text(caption)
                .font(.system(size: 12))
                .foregroundStyle(SlidesChrome.mute)

            LazyVGrid(columns: templateColumns, alignment: .leading, spacing: 18) {
                ForEach(templates) { template in
                    templateCard(template)
                }
            }
        }
    }

    private func templateCard(_ template: DemoDecks.Template) -> some View {
        Button {
            createAndOpen(deck: template.make(), suggestedName: template.title)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Image(nsImage: templateThumbnail(template))
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(SlidesChrome.line))
                    .shadow(color: .black.opacity(0.08), radius: 8, y: 3)

                Text(template.title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(SlidesChrome.ink)
                    .lineLimit(1)
                Text(template.subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(SlidesChrome.mute)
                    .lineLimit(1)
                Text(template.badge)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(SlidesChrome.blue)
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
    }

    private func templateThumbnail(_ template: DemoDecks.Template) -> NSImage {
        let pointSize = CGSize(width: 420, height: 236)
        let scale = NSScreen.main?.backingScaleFactor ?? 2
        return RenderCache.thumbnail(
            slideID: "demo-\(template.id)",
            revision: 1,
            size: pointSize,
            scale: scale
        ) {
            let deck = template.make()
            let slide = deck.slides.first ?? .blank()
            return SlideRenderer.image(of: slide, size: pointSize, scale: scale)
        }
    }

    // MARK: - Local library (saved on this Mac)

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Your presentations")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(SlidesChrome.ink)
                Spacer()
                if !library.isEmpty {
                    Button("Clear library") {
                        FoliosLibrary.clearAll()
                        refreshLibrary()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(SlidesChrome.blue)
                }
            }
            Text("Saved on this Mac — reopen anytime, fully offline.")
                .font(.system(size: 12))
                .foregroundStyle(SlidesChrome.mute)

            if library.isEmpty {
                Text("Upload a .pptx or start a template — it stays here after you quit.")
                    .font(.system(size: 13))
                    .foregroundStyle(SlidesChrome.mute)
                    .padding(.vertical, 8)
            } else {
                LazyVGrid(columns: recentColumns, alignment: .leading, spacing: 18) {
                    ForEach(library) { entry in
                        libraryCard(entry)
                    }
                }
            }
        }
    }

    private func libraryCard(_ entry: FoliosLibrary.Entry) -> some View {
        Button {
            open(entry.url)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Image(nsImage: libraryThumbnail(entry))
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(SlidesChrome.line))
                    .shadow(color: .black.opacity(0.06), radius: 6, y: 2)

                Text(entry.title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(SlidesChrome.ink)
                    .lineLimit(2)
                Text("On this Mac")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(SlidesChrome.mute)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Reveal in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([entry.url])
            }
            Button("Remove from library", role: .destructive) {
                FoliosLibrary.remove(entry)
                refreshLibrary()
            }
        }
    }

    private func libraryThumbnail(_ entry: FoliosLibrary.Entry) -> NSImage {
        let pointSize = CGSize(width: 420, height: 236)
        let scale = NSScreen.main?.backingScaleFactor ?? 2
        let revision = Int(entry.updatedAt.timeIntervalSince1970)
        return RenderCache.thumbnail(
            slideID: "lib-\(entry.id)",
            revision: revision,
            size: pointSize,
            scale: scale
        ) {
            if let data = try? Data(contentsOf: entry.url),
               let deck = try? FoliosCodec.decode(data),
               let slide = deck.slides.first {
                return SlideRenderer.image(of: slide, size: pointSize, scale: scale)
            }
            return NSImage(size: pointSize)
        }
    }

    // MARK: - Actions

    private func refreshLibrary() {
        library = FoliosLibrary.loadEntries()
    }

    private func newBlank() {
        createAndOpen(deck: DemoDecks.starters.first(where: { $0.id == "blank" })!.make(), suggestedName: "Untitled presentation")
    }

    private func openExisting() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [PPTXImporter.powerpointType, .foliosDeck]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.title = "Open presentation"
        panel.message = "Choose a .pptx or .folios file. It will be saved locally in PresentDeck."
        panel.prompt = "Open"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        open(url)
    }

    private func open(_ url: URL) {
        if url.pathExtension.lowercased() == "pptx" {
            importPPTX(url)
            return
        }
        // If this .folios isn't already in the library folder, copy it in.
        let libraryRoot = FoliosLibrary.root.standardizedFileURL
        if url.standardizedFileURL.deletingLastPathComponent() != libraryRoot {
            do {
                let deck = try FoliosCodec.decode(Data(contentsOf: url))
                let saved = try FoliosLibrary.importAndSave(
                    deck: deck,
                    suggestedName: url.deletingPathExtension().lastPathComponent,
                    sourceName: url.lastPathComponent
                )
                openLibraryFile(saved)
            } catch {
                importError = error.localizedDescription
            }
            return
        }
        FoliosLibrary.touch(url: url)
        openLibraryFile(url)
    }

    private func openLibraryFile(_ url: URL) {
        NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, error in
            if let error {
                importError = error.localizedDescription
                return
            }
            FoliosLibrary.touch(url: url)
            refreshLibrary()
            onOpenDocument()
        }
    }

    private func importPPTX(_ url: URL) {
        isImporting = true
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let deck = try PPTXImporter.importDeck(from: url)
                DispatchQueue.main.async {
                    isImporting = false
                    createAndOpen(
                        deck: deck,
                        suggestedName: url.deletingPathExtension().lastPathComponent,
                        sourceName: url.lastPathComponent
                    )
                }
            } catch {
                DispatchQueue.main.async {
                    isImporting = false
                    importError = error.localizedDescription
                }
            }
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            var url: URL?
            if let data = item as? Data {
                url = URL(dataRepresentation: data, relativeTo: nil)
            } else if let value = item as? URL {
                url = value
            }
            guard let url else { return }
            DispatchQueue.main.async {
                open(url)
            }
        }
        return true
    }

    private func createAndOpen(deck: FoliosDeck, suggestedName: String, sourceName: String? = nil) {
        do {
            let fileURL = try FoliosLibrary.importAndSave(
                deck: deck,
                suggestedName: suggestedName,
                sourceName: sourceName
            )
            openLibraryFile(fileURL)
        } catch {
            importError = error.localizedDescription
        }
    }
}

enum WelcomeWindowController {
    static let windowID = "folios.welcome"
}

extension Notification.Name {
    static let foliosShowWelcome = Notification.Name("foliosShowWelcome")
}
