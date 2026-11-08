import Foundation
import AppKit

/// Local-only presentation library. Decks live on disk under Application Support — no cloud.
enum FoliosLibrary {
    struct Entry: Identifiable, Codable, Equatable {
        var id: String
        var title: String
        var fileName: String
        var sourceName: String?
        var updatedAt: Date

        var url: URL { root.appendingPathComponent(fileName) }
    }

    private static let indexName = "library.json"

    static var root: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        let dir = base.appendingPathComponent("Folios/Library", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static var indexURL: URL { root.appendingPathComponent(indexName) }

    static func loadEntries() -> [Entry] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: indexURL),
              let decoded = try? decoder.decode([Entry].self, from: data) else {
            return scanFallback()
        }
        // Drop missing files; keep newest first.
        let existing = decoded.filter { FileManager.default.fileExists(atPath: $0.url.path) }
            .sorted { $0.updatedAt > $1.updatedAt }
        if existing.count != decoded.count {
            saveEntries(existing)
        }
        return existing
    }

    /// Import any .pptx / .folios into the local library and return the saved .folios URL.
    @discardableResult
    static func importAndSave(deck: FoliosDeck, suggestedName: String, sourceName: String? = nil) throws -> URL {
        var deck = deck
        if deck.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            deck.title = suggestedName
        }
        let safeBase = sanitize(suggestedName.isEmpty ? deck.title : suggestedName)
        var fileName = "\(safeBase).folios"
        var dest = root.appendingPathComponent(fileName)
        var n = 2
        while FileManager.default.fileExists(atPath: dest.path) {
            fileName = "\(safeBase) \(n).folios"
            dest = root.appendingPathComponent(fileName)
            n += 1
        }
        let data = try FoliosCodec.encode(deck)
        try data.write(to: dest, options: .atomic)

        var entries = loadEntries()
        let entry = Entry(
            id: UUID().uuidString,
            title: deck.title,
            fileName: fileName,
            sourceName: sourceName,
            updatedAt: Date()
        )
        entries.removeAll { $0.fileName == fileName }
        entries.insert(entry, at: 0)
        saveEntries(entries)
        NSDocumentController.shared.noteNewRecentDocumentURL(dest)
        return dest
    }

    static func touch(url: URL) {
        var entries = loadEntries()
        guard let idx = entries.firstIndex(where: { $0.url.standardizedFileURL == url.standardizedFileURL }) else { return }
        entries[idx].updatedAt = Date()
        if let deck = try? FoliosCodec.decode(Data(contentsOf: url)) {
            entries[idx].title = deck.title
        }
        let moved = entries.remove(at: idx)
        entries.insert(moved, at: 0)
        saveEntries(entries)
    }

    static func remove(_ entry: Entry) {
        try? FileManager.default.removeItem(at: entry.url)
        var entries = loadEntries()
        entries.removeAll { $0.id == entry.id }
        saveEntries(entries)
    }

    static func clearAll() {
        for entry in loadEntries() {
            try? FileManager.default.removeItem(at: entry.url)
        }
        saveEntries([])
    }

    private static func saveEntries(_ entries: [Entry]) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(entries) else { return }
        try? data.write(to: indexURL, options: .atomic)
    }

    private static func scanFallback() -> [Entry] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let files = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles])) ?? []
        let entries: [Entry] = files
            .filter { $0.pathExtension.lowercased() == "folios" }
            .compactMap { url in
                let title = (try? FoliosCodec.decode(Data(contentsOf: url)))?.title
                    ?? url.deletingPathExtension().lastPathComponent
                let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date()
                return Entry(
                    id: url.lastPathComponent,
                    title: title,
                    fileName: url.lastPathComponent,
                    sourceName: nil,
                    updatedAt: date
                )
            }
            .sorted { $0.updatedAt > $1.updatedAt }
        if !entries.isEmpty { saveEntries(entries) }
        return entries
    }

    private static func sanitize(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleaned = trimmed
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        return cleaned.isEmpty ? "Untitled presentation" : String(cleaned.prefix(80))
    }
}
