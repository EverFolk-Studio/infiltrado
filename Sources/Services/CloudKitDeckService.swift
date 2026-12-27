import CloudKit
import Foundation
import Observation

/// Fetches community decks from the CloudKit public database and mirrors user-created decks
/// into the private iCloud database when available.
/// Any failure (no iCloud account, missing container, Simulator, offline) resolves softly and
/// leaves the built-in offline decks and local custom decks untouched.
@MainActor
@Observable
final class CloudKitDeckService {
    enum LoadState: Equatable {
        case idle
        case loading
        case loaded(Int)
        case unavailable(String)
    }

    static let recordType = "CommunityDeck"
    static let customRecordType = "CustomDeck"
    static let payloadField = "payload"
    static let communityPageSize = 50
    static let maxCommunityPages = 10

    /// One page of community decks returned by the test seam, plus whether another cursor page exists.
    struct CommunityDeckPage {
        let decks: [WordDeck]
        let hasMore: Bool
    }

    private(set) var communityDecks: [WordDeck] = []
    private(set) var state: LoadState = .idle

    @ObservationIgnored private let containerIdentifier: String?
    @ObservationIgnored private var container: CKContainer?
    /// Test seam: lets unit tests exercise the save path without a real iCloud account.
    @ObservationIgnored private let saveHandler: (@MainActor (WordDeck) async -> Bool)?
    /// Test seam: lets unit tests exercise the delete path without a real iCloud account.
    @ObservationIgnored private let deleteHandler: (@MainActor (String) async -> Bool)?
    /// Test seam: lets unit tests exercise cursor pagination without real iCloud.
    /// Receives the zero-based page index and returns that page plus whether more pages remain.
    @ObservationIgnored private let fetchPageHandler: (@MainActor (Int) async throws -> CommunityDeckPage)?

    init(
        containerIdentifier: String? = nil,
        saveHandler: (@MainActor (WordDeck) async -> Bool)? = nil,
        deleteHandler: (@MainActor (String) async -> Bool)? = nil,
        fetchPageHandler: (@MainActor (Int) async throws -> CommunityDeckPage)? = nil
    ) {
        self.containerIdentifier = containerIdentifier
        self.saveHandler = saveHandler
        self.deleteHandler = deleteHandler
        self.fetchPageHandler = fetchPageHandler
    }

    @discardableResult
    func fetchCommunityDecks() async -> [WordDeck] {
        state = .loading
        do {
            var collected: [WordDeck]

            if let fetchPageHandler {
                collected = try await fetchCommunityDecksViaTestSeam(fetchPageHandler)
            } else {
                let container = resolvedContainer()
                let accountStatus = try await container.accountStatus()

                guard accountStatus == .available else {
                    let reason = Self.message(for: accountStatus)
                    state = .unavailable(reason)
                    return communityDecks
                }

                collected = try await fetchAllCommunityDeckPages(from: container.publicCloudDatabase)
            }

            let unique = Dictionary(grouping: collected, by: \.id).compactMap { $0.value.first }
            communityDecks = unique.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            state = .loaded(communityDecks.count)
            return communityDecks
        } catch {
            state = .unavailable("Mazos de la comunidad no disponibles. Se usan los mazos incluidos.")
            return communityDecks
        }
    }

    private func fetchCommunityDecksViaTestSeam(
        _ handler: @MainActor (Int) async throws -> CommunityDeckPage
    ) async throws -> [WordDeck] {
        var collected: [WordDeck] = []
        for pageIndex in 0..<Self.maxCommunityPages {
            let page = try await handler(pageIndex)
            collected.append(contentsOf: page.decks)
            guard page.hasMore else { break }
        }
        return collected
    }

    private func fetchAllCommunityDeckPages(from database: CKDatabase) async throws -> [WordDeck] {
        let query = CKQuery(recordType: Self.recordType, predicate: NSPredicate(value: true))
        var collected: [WordDeck] = []
        var cursor: CKQueryOperation.Cursor?

        for pageIndex in 0..<Self.maxCommunityPages {
            let matchResults: [(CKRecord.ID, Result<CKRecord, any Error>)]
            let nextCursor: CKQueryOperation.Cursor?

            if let currentCursor = cursor {
                let response = try await database.records(
                    continuingMatchFrom: currentCursor,
                    desiredKeys: [Self.payloadField],
                    resultsLimit: Self.communityPageSize
                )
                matchResults = response.matchResults
                nextCursor = response.queryCursor
            } else {
                let response = try await database.records(
                    matching: query,
                    inZoneWith: nil,
                    desiredKeys: [Self.payloadField],
                    resultsLimit: Self.communityPageSize
                )
                matchResults = response.matchResults
                nextCursor = response.queryCursor
            }

            for (_, result) in matchResults {
                if case .success(let record) = result, let deck = Self.decode(record) {
                    collected.append(deck)
                }
            }

            guard pageIndex < Self.maxCommunityPages - 1, let nextCursor else { break }
            cursor = nextCursor
        }
        return collected
    }

    /// Best-effort upload of a custom deck to the user's private iCloud database.
    /// Returns `false` silently when iCloud is unavailable (Simulator, offline, no account);
    /// local persistence in `CustomDeckStore` is always the source of truth.
    @discardableResult
    func saveCustomDeck(_ deck: WordDeck) async -> Bool {
        guard deck.isCustom, !deck.title.isEmpty, deck.pairs.count >= CustomDeckDraft.minimumPairs else {
            return false
        }
        if let saveHandler {
            return await saveHandler(deck)
        }
        do {
            let container = resolvedContainer()
            guard try await container.accountStatus() == .available else {
                return false
            }
            guard let payload = Self.encode(deck) else {
                return false
            }
            let recordID = CKRecord.ID(recordName: deck.id)
            let record = CKRecord(recordType: Self.customRecordType, recordID: recordID)
            record[Self.payloadField] = payload
            _ = try await container.privateCloudDatabase.save(record)
            return true
        } catch {
            return false
        }
    }

    /// Best-effort removal of a custom deck from the user's private iCloud database.
    /// Returns `false` silently when iCloud is unavailable; local persistence is the source of truth.
    @discardableResult
    func deleteCustomDeck(id: String) async -> Bool {
        guard !id.isEmpty else { return false }
        if let deleteHandler {
            return await deleteHandler(id)
        }
        do {
            let container = resolvedContainer()
            guard try await container.accountStatus() == .available else {
                return false
            }
            _ = try await container.privateCloudDatabase.deleteRecord(withID: CKRecord.ID(recordName: id))
            return true
        } catch {
            return false
        }
    }

    static func encode(_ deck: WordDeck) -> String? {
        guard let data = try? JSONEncoder().encode(deck) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func resolvedContainer() -> CKContainer {
        if let container { return container }
        let newContainer: CKContainer
        if let containerIdentifier {
            newContainer = CKContainer(identifier: containerIdentifier)
        } else {
            newContainer = CKContainer.default()
        }
        container = newContainer
        return newContainer
    }

    private static func decode(_ record: CKRecord) -> WordDeck? {
        guard let payload = record[payloadField] as? String,
              let data = payload.data(using: .utf8),
              let deck = try? JSONDecoder().decode(WordDeck.self, from: data),
              !deck.id.isEmpty,
              !deck.title.isEmpty,
              !deck.pairs.isEmpty
        else {
            return nil
        }
        return deck
    }

    private static func message(for status: CKAccountStatus) -> String {
        switch status {
        case .available:
            "Mazos de la comunidad disponibles."
        case .noAccount:
            "Inicia sesión en iCloud para ver mazos de la comunidad. Se usan los mazos incluidos."
        case .restricted:
            "iCloud está restringido en este dispositivo. Se usan los mazos incluidos."
        case .couldNotDetermine:
            "No se pudo comprobar iCloud. Se usan los mazos incluidos."
        case .temporarilyUnavailable:
            "iCloud no está disponible temporalmente. Se usan los mazos incluidos."
        @unknown default:
            "CloudKit no está disponible. Se usan los mazos incluidos."
        }
    }
}
