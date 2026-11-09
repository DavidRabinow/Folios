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
                Button("New PresentDeck Deck") {
                    try? NSDocumentController.shared.openUntitledDocumentAndDisplay(true)
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("Home / Welcome…") {
                    if let app = AppDelegate.shared {
                        app.goHome()
                    } else {
                        NotificationCenter.default.post(name: .foliosShowWelcome, object: nil)
                    }
                }
                .keyboardShortcut("1", modifiers: [.command, .shift])
            }

            CommandGroup(after: .newItem) {
                Button("Open PowerPoint…") {
                    NotificationCenter.default.post(name: .foliosOpenPPTX, object: nil)
                    openPowerPoint()
                }
                .keyboardShortcut("o", modifiers: .command)
            }

            CommandGroup(replacing: .printItem) {
                Button("Print…") { notify("folios.print") }
                    .keyboardShortcut("p", modifiers: .command)
                Button("Export PDF…") { notify("folios.exportPDF") }
                    .keyboardShortcut("e", modifiers: [.command, .shift])
            }

            CommandMenu("View") {
                Button("Show Ruler") { notify("folios.toggleRulers") }
                    .keyboardShortcut("r", modifiers: [.command, .shift])
                Button("Show Speaker Notes") { notify("folios.toggleNotes") }
                Divider()
                Button("Fit") { NotificationCenter.default.post(name: Notification.Name("folios.zoomFit"), object: nil) }
            }

            CommandMenu("Insert") {
                Button("Text Box") { notify("folios.insertText") }
                    .keyboardShortcut("t", modifiers: [.command, .option])
                Button("Rectangle") { notify("folios.insertRect") }
                Button("Ellipse") { notify("folios.insertEllipse") }
                Button("Line") { notify("folios.insertLine") }
                Button("Image…") { notify("folios.insertImage") }
            }

            CommandMenu("Format") {
                Button("Bold") { notify("folios.formatBold") }
                    .keyboardShortcut("b", modifiers: .command)
                Button("Italic") { notify("folios.formatItalic") }
                    .keyboardShortcut("i", modifiers: .command)
                Button("Underline") { notify("folios.formatUnderline") }
                    .keyboardShortcut("u", modifiers: .command)
                Divider()
                Button("Clear formatting") { notify("folios.clearFormatting") }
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

            CommandMenu("Arrange") {
                Button("Bring to Front") { notify("folios.bringFront") }
                    .keyboardShortcut("]", modifiers: [.command, .shift])
                Button("Send to Back") { notify("folios.sendBack") }
                    .keyboardShortcut("[", modifiers: [.command, .shift])
                Divider()
                Button("Duplicate Objects") { notify("folios.duplicateObjects") }
                    .keyboardShortcut("d", modifiers: .command)
            }

            CommandMenu("Tools") {
                Button("Export PDF…") { notify("folios.exportPDF") }
                    .keyboardShortcut("e", modifiers: [.command, .shift])
            }

            CommandGroup(after: .help) {
                Button("About PresentDeck") { showAbout() }
            }
        }

        Settings {
            Form {
                Text("PresentDeck is a local-first presentation editor.")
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
        alert.messageText = "PresentDeck"
        alert.informativeText = "Offline presentation editor.\nOpen .pptx · Export PDF\nVersion 0.2.0 (2) · 1280 × 720"
        alert.runModal()
    }

    private func openPowerPoint() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [PPTXImporter.powerpointType]
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.title = "Open PowerPoint"
        panel.message = "Choose a .pptx presentation. It will be saved locally in PresentDeck."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let deck = try PPTXImporter.importDeck(from: url)
            let fileURL = try FoliosLibrary.importAndSave(
                deck: deck,
                suggestedName: url.deletingPathExtension().lastPathComponent,
                sourceName: url.lastPathComponent
            )
            NSDocumentController.shared.openDocument(withContentsOf: fileURL, display: true) { _, _, _ in }
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}

extension Notification.Name {
    static let foliosOpenPPTX = Notification.Name("foliosOpenPPTX")
}
