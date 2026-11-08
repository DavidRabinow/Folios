import SwiftUI
import AppKit

@main
struct FoliosApp: App {
    var body: some Scene {
        DocumentGroup(newDocument: { FoliosDocument() }) { file in
            EditorView(document: file.document)
                .frame(minWidth: 1100, minHeight: 700)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Folios Deck") {
                    NSDocumentController.shared.newDocument(nil)
                }
                .keyboardShortcut("n", modifiers: .command)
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
        alert.informativeText = "Offline presentation editor.\nVersion 0.1.0\nDesign units: 1280 × 720"
        alert.runModal()
    }
}
