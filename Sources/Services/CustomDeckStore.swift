import Foundation
import Observation

/// Offline-first persistence for user-created decks: a small JSON file inside Application Support.
/// Everything stays on-device; CloudKit sync is optional and never blocks local saving.
@MainActor
@Observable
final class CustomDeckStore {
    private(set) var decks: [WordDeck] = []

    @ObservationIgnored private let fileURL: URL

    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? Self.defaultFileURL()
        load()
    }

    static func defaultFileURL() -> URL {
        let manager = FileManager.default
        let base = (try? manager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )) ?? manager.temporaryDirectory
        return base
            .appendingPathComponent("Infiltrado", isDirectory: true)
            .appendingPathComponent("custom-decks.json")
    }

    func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([WordDeck].self, from: data)
        else {
            decks = []
            return
        }
        decks = decoded.filter { $0.isCustom && !$0.title.isEmpty && !$0.pairs.isEmpty }
    }

    @discardableResult
    func add(_ deck: WordDeck) -> Bool {
        guard deck.isCustom, !deck.title.isEmpty, deck.pairs.count >= CustomDeckDraft.minimumPairs else {
            return false
        }
        if let index = decks.firstIndex(where: { $0.id == deck.id }) {
            decks[index] = deck
        } else {
            decks.append(deck)
        }
        persist()
        return true
    }

    @discardableResult
    func remove(id: String) -> Bool {
        let previousCount = decks.count
        decks.removeAll { $0.id == id }
        guard decks.count != previousCount else { return false }
        persist()
        return true
    }

    private func persist() {
        do {
            let directory = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(decks)
            try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
        } catch {
            // Silent fallback: the in-memory list still works for the current session.
        }
    }
}
