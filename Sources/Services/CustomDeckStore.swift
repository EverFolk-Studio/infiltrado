import Foundation
import Observation

/// Offline-first persistence for user-created decks: a small JSON file inside Application Support.
/// Everything stays on-device; CloudKit sync is optional and never blocks local saving.
@MainActor
@Observable
final class CustomDeckStore {
    private(set) var decks: [WordDeck] = []

    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private let diskWriter: CustomDeckDiskWriter
    @ObservationIgnored private var pendingSnapshot: [WordDeck]?
    @ObservationIgnored private var writeTask: Task<Void, Never>?

    init(fileURL: URL? = nil) {
        let resolvedURL = fileURL ?? Self.defaultFileURL()
        self.fileURL = resolvedURL
        self.diskWriter = CustomDeckDiskWriter(fileURL: resolvedURL)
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

    /// Waits until every scheduled snapshot has been encoded and written to disk.
    /// Exposed so tests can assert persistence deterministically without sleeping.
    func flushPendingWrites() async {
        while let task = writeTask {
            await task.value
        }
    }

    /// Coalesces rapid mutations into a single ordered background write chain.
    /// The in-memory `decks` array is already updated synchronously by the caller.
    private func persist() {
        pendingSnapshot = decks
        guard writeTask == nil else { return }
        let writer = diskWriter
        writeTask = Task { [weak self] in
            while let self, let snapshot = self.pendingSnapshot {
                self.pendingSnapshot = nil
                await writer.write(snapshot)
            }
            self?.writeTask = nil
        }
    }

    /// Returns pretty-printed JSON data of the current `decks` array.
    func exportJSONData() -> Data? {
        let encoded = try? JSONEncoder().encode(decks)
        return encoded?.prettyPrinted
    }

    /// Clears `decks` and deletes the persistent JSON file, cancelling pending writes.
    func removeAll() {
        writeTask?.cancel()
        writeTask = nil
        pendingSnapshot = nil
        decks.removeAll()
        do {
            try FileManager.default.removeItem(at: fileURL)
        } catch {
            // Silent fallback: in-memory state is already cleared.
        }
    }
}

extension Data {
    /// Returns the data pretty-printed with 2-space indentation.
    var prettyPrinted: Data? {
        guard let jsonObject = try? JSONSerialization.jsonObject(with: self, options: []),
              let prettyData = try? JSONSerialization.data(withJSONObject: jsonObject, options: [.prettyPrinted])
        else { return nil }
        return prettyData
    }
}

/// Serializes JSON encoding and disk writes off the main actor.
/// Actor isolation guarantees writes land in order and never race with each other.
private actor CustomDeckDiskWriter {
    private let fileURL: URL

    init(fileURL: URL) {
        self.fileURL = fileURL
    }

    func write(_ decks: [WordDeck]) {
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
