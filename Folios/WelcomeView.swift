import SwiftUI
import AppKit
import UniformTypeIdentifiers

private enum FoliosChrome {
    static let blue = Color(red: 0.102, green: 0.451, blue: 0.910) // #1a73e8
    static let softBlue = Color(red: 0.827, green: 0.890, blue: 0.992) // #d3e3fd
    static let ink = Color(red: 0.125, green: 0.129, blue: 0.141) // #202124
    static let mute = Color(red: 0.373, green: 0.388, blue: 0.412)
    static let canvas = Color(red: 0.941, green: 0.949, blue: 0.961) // #f0f2f5
    static let line = Color(red: 0.890, green: 0.902, blue: 0.922)
}

struct WelcomeView: View {
    var onOpenDocument: () -> Void = {}
    @State private var recents: [URL] = []
    @State private var importError: String?
    @State private var isImporting = false

    private let columns = [GridItem(.adaptive(minimum: 210, maximum: 260), spacing: 20)]

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    startSection
                    recentSection
                }
                .padding(.horizontal, 36)
                .padding(.vertical, 28)
                .frame(maxWidth: 1100)
                .frame(maxWidth: .infinity)
            }
            .background(FoliosChrome.canvas)
        }
        .frame(minWidth: 980, minHeight: 640)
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
        .onAppear(perform: refreshRecents)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshRecents()
        }
    }

    private var topBar: some View {
        HStack(spacing: 14) {
            HStack(spacing: 10) {
                if let icon = NSApp.applicationIconImage {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: 34, height: 34)
                }
                Text("Folios")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(FoliosChrome.ink)
            }

            Spacer()

            Button(action: openExisting) {
                Label("Open PowerPoint", systemImage: "folder")
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.plain)
            .background(Capsule().fill(Color.white))
            .overlay(Capsule().stroke(FoliosChrome.line, lineWidth: 1))
            .keyboardShortcut("o", modifiers: .command)

            Button(action: newBlank) {
                Label("New presentation", systemImage: "plus")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color(red: 0.067, green: 0.157, blue: 0.298))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
            }
            .buttonStyle(.plain)
            .background(Capsule().fill(FoliosChrome.softBlue))
            .keyboardShortcut("n", modifiers: .command)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 14)
        .background(Color.white)
        .overlay(alignment: .bottom) {
            Rectangle().fill(FoliosChrome.line).frame(height: 1)
        }
    }

    private var startSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Start a new presentation")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(FoliosChrome.ink)

            HStack(alignment: .top, spacing: 18) {
                templateCard(
                    title: "Blank",
                    subtitle: "16:9",
                    action: newBlank
                ) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.white)
                        Image(systemName: "plus")
                            .font(.system(size: 36, weight: .light))
                            .foregroundStyle(FoliosChrome.blue)
                    }
                }

                templateCard(
                    title: "Field Notes",
                    subtitle: "Sample deck",
                    action: openFieldNotes
                ) {
                    Image(nsImage: SlideRenderer.image(of: SampleDeck.fieldNotes().slides[0], size: CGSize(width: 420, height: 236)))
                        .resizable()
                        .scaledToFill()
                }

                templateCard(
                    title: "Open .pptx",
                    subtitle: "Import slides",
                    action: openExisting
                ) {
                    ZStack {
                        LinearGradient(
                            colors: [Color(red: 0.90, green: 0.45, blue: 0.22), Color(red: 0.75, green: 0.22, blue: 0.17)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        VStack(spacing: 8) {
                            Image(systemName: "doc.richtext.fill")
                                .font(.system(size: 34))
                                .foregroundStyle(.white)
                            Text("PPTX")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white.opacity(0.95))
                        }
                    }
                }

                Spacer(minLength: 0)
            }
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Recent presentations")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(FoliosChrome.ink)
                Spacer()
                if !recents.isEmpty {
                    Button("Clear recents") {
                        NSDocumentController.shared.clearRecentDocuments(nil)
                        refreshRecents()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(FoliosChrome.blue)
                }
            }

            if recents.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "rectangle.stack")
                        .font(.system(size: 40, weight: .light))
                        .foregroundStyle(FoliosChrome.mute.opacity(0.45))
                    Text("No recent presentations")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(FoliosChrome.mute)
                    Text("Open a .pptx deck or start from blank — export to PDF anytime.")
                        .font(.system(size: 13))
                        .foregroundStyle(FoliosChrome.mute.opacity(0.85))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 56)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(FoliosChrome.line, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.55)))
                )
            } else {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 22) {
                    ForEach(recents, id: \.self) { url in
                        recentCard(url)
                    }
                }
            }
        }
    }

    private func templateCard<Thumb: View>(
        title: String,
        subtitle: String,
        action: @escaping () -> Void,
        @ViewBuilder thumb: () -> Thumb
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                thumb()
                    .frame(width: 210, height: 118)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(FoliosChrome.line, lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.06), radius: 8, y: 3)

                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(FoliosChrome.ink)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(FoliosChrome.mute)
            }
        }
        .buttonStyle(.plain)
    }

    private func recentCard(_ url: URL) -> some View {
        Button {
            open(url)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.white)
                    Image(systemName: url.pathExtension.lowercased() == "pptx" ? "doc.richtext" : "rectangle.stack")
                        .font(.system(size: 28))
                        .foregroundStyle(url.pathExtension.lowercased() == "pptx"
                                         ? Color(red: 0.80, green: 0.30, blue: 0.16)
                                         : FoliosChrome.blue)
                }
                .frame(height: 118)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(FoliosChrome.line, lineWidth: 1))
                .shadow(color: .black.opacity(0.05), radius: 6, y: 2)

                Text(url.deletingPathExtension().lastPathComponent)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(FoliosChrome.ink)
                    .lineLimit(2)
                Text(url.pathExtension.uppercased())
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(FoliosChrome.mute)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Reveal in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([url])
            }
            Button("Remove from Recents", role: .destructive) {
                removeRecent(url)
            }
        }
    }

    private func refreshRecents() {
        recents = NSDocumentController.shared.recentDocumentURLs.filter {
            let ext = $0.pathExtension.lowercased()
            return ext == "pptx" || ext == "folios"
        }
    }

    private func newBlank() {
        do {
            try NSDocumentController.shared.openUntitledDocumentAndDisplay(true)
            onOpenDocument()
        } catch {
            importError = error.localizedDescription
        }
    }

    private func openFieldNotes() {
        createAndOpen(deck: SampleDeck.fieldNotes(), suggestedName: "Field Notes")
    }

    private func openExisting() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [PPTXImporter.powerpointType]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.title = "Open PowerPoint"
        panel.message = "Choose a .pptx presentation to open in Folios."
        panel.prompt = "Open"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        open(url)
    }

    private func open(_ url: URL) {
        if url.pathExtension.lowercased() == "pptx" {
            importPPTX(url)
            return
        }
        NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, error in
            if let error {
                importError = error.localizedDescription
                return
            }
            NSDocumentController.shared.noteNewRecentDocumentURL(url)
            refreshRecents()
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
                    createAndOpen(deck: deck, suggestedName: url.deletingPathExtension().lastPathComponent)
                    NSDocumentController.shared.noteNewRecentDocumentURL(url)
                    refreshRecents()
                }
            } catch {
                DispatchQueue.main.async {
                    isImporting = false
                    importError = error.localizedDescription
                }
            }
        }
    }

    private func removeRecent(_ url: URL) {
        let remaining = NSDocumentController.shared.recentDocumentURLs.filter { $0 != url }
        NSDocumentController.shared.clearRecentDocuments(nil)
        for item in remaining.reversed() {
            NSDocumentController.shared.noteNewRecentDocumentURL(item)
        }
        refreshRecents()
    }

    private func createAndOpen(deck: FoliosDeck, suggestedName: String) {
        do {
            let data = try FoliosCodec.encode(deck)
            let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            let foliosDir = dir.appendingPathComponent("Folios", isDirectory: true)
            try FileManager.default.createDirectory(at: foliosDir, withIntermediateDirectories: true)
            var fileURL = foliosDir.appendingPathComponent("\(suggestedName).folios")
            var n = 2
            while FileManager.default.fileExists(atPath: fileURL.path) {
                fileURL = foliosDir.appendingPathComponent("\(suggestedName) \(n).folios")
                n += 1
            }
            try data.write(to: fileURL)
            NSDocumentController.shared.openDocument(withContentsOf: fileURL, display: true) { _, _, error in
                if let error {
                    importError = error.localizedDescription
                    return
                }
                NSDocumentController.shared.noteNewRecentDocumentURL(fileURL)
                refreshRecents()
                onOpenDocument()
            }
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
