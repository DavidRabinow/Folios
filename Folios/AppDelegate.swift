import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Reliable access from SwiftUI (NSApp.delegate cast can fail with DocumentGroup).
    static weak var shared: AppDelegate?

    private var welcomeWindow: NSWindow?

    func applicationWillFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        // Stop macOS from reopening the last document windows on every launch.
        UserDefaults.standard.set(false, forKey: "NSQuitAlwaysKeepsWindows")
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleShowWelcome),
            name: .foliosShowWelcome,
            object: nil
        )
        DispatchQueue.main.async { [weak self] in
            // Close anything restored from the previous session.
            for document in NSDocumentController.shared.documents {
                document.close()
            }
            self?.showWelcome()
        }
    }

    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            showWelcome()
            return false
        }
        return true
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        false
    }

    /// Flush open decks to disk before quitting so library stays current.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        saveAllOpenDocuments {
            NSApp.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    @objc private func handleShowWelcome() {
        goHome()
    }

    /// Save open decks, then show the welcome / library window.
    func goHome() {
        saveAllOpenDocuments { [weak self] in
            self?.showWelcome()
        }
    }

    func showWelcome() {
        if let welcomeWindow {
            welcomeWindow.contentViewController = NSHostingController(rootView: makeWelcomeRoot())
            if welcomeWindow.isMiniaturized {
                welcomeWindow.deminiaturize(nil)
            }
            welcomeWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(contentViewController: NSHostingController(rootView: makeWelcomeRoot()))
        window.identifier = NSUserInterfaceItemIdentifier(WelcomeWindowController.windowID)
        window.title = "Welcome to PresentDeck"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.setContentSize(NSSize(width: 1080, height: 720))
        window.minSize = NSSize(width: 900, height: 600)
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        welcomeWindow = window
    }

    private func makeWelcomeRoot() -> WelcomeView {
        WelcomeView(onOpenDocument: { [weak self] in
            self?.welcomeWindow?.orderOut(nil)
        })
    }

    private func saveAllOpenDocuments(completion: @escaping () -> Void) {
        let docs = NSDocumentController.shared.documents
        guard !docs.isEmpty else {
            completion()
            return
        }
        let group = DispatchGroup()
        for document in docs {
            group.enter()
            // Prefer autosave so library .folios files stay current without Save dialogs.
            document.autosave(withImplicitCancellability: false) { _error in
                if let url = document.fileURL {
                    FoliosLibrary.touch(url: url)
                }
                group.leave()
            }
        }
        group.notify(queue: .main, execute: completion)
    }
}
