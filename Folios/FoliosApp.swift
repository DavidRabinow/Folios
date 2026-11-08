import SwiftUI
import AppKit

@main
struct FoliosApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        DocumentGroup(newDocument: { FoliosDocument() }) { file in
            EditorView(document: file.document)
                .frame(minWidth: 1100, minHeight: 700)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Folios Deck") {
                    try? NSDocumentController.shared.openUntitledDocumentAndDisplay(true)
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("Welcome to Folios") {
                    (NSApp.delegate as? AppDelegate)?.showWelcome()
                }
            }

            CommandGroup(after: .newItem) {
                Button("Open PowerPoint…") {
                    NotificationCenter.default.post(name: .foliosOpenPPTX, object: nil)
                    openPowerPoint()
                }
                .keyboardShortcut("o", modifiers: .command)
            }

            CommandMenu("Slide") {
                Button("New Blank Slide") { notify("folios.newBlankSlide") }
                    .keyboardShortcut("n", modifiers: [.command, .option])
                Button("Duplicate Slide") { notify("folios.duplicateSlide") }
                    .keyboardShortcut("d", modifiers: [.command, .option])
                Button("Delete Slide") { notify("folios.deleteSlide") }
                Divider()
                Button("From Beginning") { notify("folios.presentFromStart") }
                    .keyboardShortcut("p", modifiers: [.command, .shift])
            }

            CommandMenu("Insert") {
                Button("Text Box") { notify("folios.insertText") }
                    .keyboardShortcut("t", modifiers: [.command, .option])
                Button("Rectangle") { notify("folios.insertRect") }
                Button("Ellipse") { notify("folios.insertEllipse") }
                Button("Line") { notify("folios.insertLine") }
                Button("Image…") { notify("folios.insertImage") }
            }

            CommandGroup(after: .help) {
                Button("About Folios") { showAbout() }
            }
        }

        Settings {
            Form {
                Text("Folios is a local-first presentation editor.")
                Text("Bundle ID and signing can be configured in Xcode target settings.")
                    .foregroundStyle(.secondary)
            }
            .padding()
            .frame(width: 420)
        }
    }

    private func notify(_ name: String) {
        NotificationCenter.default.post(name: Notification.Name(name), object: nil)
    }

    private func showAbout() {
        let alert = NSAlert()
        alert.messageText = "Folios"
        alert.informativeText = "Offline presentation editor.\nOpen .pptx · Export PDF\nVersion 0.1.0 · 1280 × 720"
        alert.runModal()
    }

    private func openPowerPoint() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [PPTXImporter.powerpointType]
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.title = "Open PowerPoint"
        panel.message = "Choose a .pptx presentation."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let deck = try PPTXImporter.importDeck(from: url)
            let data = try FoliosCodec.encode(deck)
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            let dir = docs.appendingPathComponent("Folios", isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let fileURL = dir.appendingPathComponent(url.deletingPathExtension().lastPathComponent + ".folios")
            try data.write(to: fileURL)
            NSDocumentController.shared.noteNewRecentDocumentURL(url)
            NSDocumentController.shared.openDocument(withContentsOf: fileURL, display: true) { _, _, _ in }
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}

extension Notification.Name {
    static let foliosOpenPPTX = Notification.Name("foliosOpenPPTX")
}
