import Foundation

enum CustomDeckValidationError: Error, Equatable, Sendable {
    case emptyTitle
    case incompletePair(position: Int)
    case notEnoughPairs(current: Int, minimum: Int)

    var message: String {
        switch self {
        case .emptyTitle:
            "Ponle un título al mazo."
        case .incompletePair(let position):
            "Completa las dos palabras de la pareja \(position) o bórrala."
        case .notEnoughPairs(let current, let minimum):
            "Añade al menos \(minimum) parejas completas. Ahora hay \(current)."
        }
    }
}

/// Editable draft behind `CustomDeckEditorSheet`. Pure value type so the validation rules
/// can be unit-tested without touching the UI or disk.
struct CustomDeckDraft: Sendable, Equatable {
    struct PairRow: Identifiable, Sendable, Equatable {
        let id: UUID
        var civilianWord: String
        var impostorWord: String
        var hint: String

        init(id: UUID = UUID(), civilianWord: String = "", impostorWord: String = "", hint: String = "") {
            self.id = id
            self.civilianWord = civilianWord
            self.impostorWord = impostorWord
            self.hint = hint
        }
    }

    static let minimumPairs = 3
    static let maxTitleLength = 36
    static let maxWordLength = 28
    static let maxHintLength = 60
    static let fallbackHint = "Sin pista"

    var title: String
    var pairs: [PairRow]

    init(title: String = "", pairs: [PairRow]? = nil) {
        self.title = title
        self.pairs = pairs ?? (0..<Self.minimumPairs).map { _ in PairRow() }
    }

    /// Number of rows that already have both words filled in.
    var completePairCount: Int {
        pairs.filter {
            !Self.clean($0.civilianWord, maxLength: Self.maxWordLength).isEmpty
                && !Self.clean($0.impostorWord, maxLength: Self.maxWordLength).isEmpty
        }.count
    }

    var validationMessage: String? {
        if case .failure(let error) = build() {
            return error.message
        }
        return nil
    }

    func build() -> Result<WordDeck, CustomDeckValidationError> {
        let cleanTitle = Self.clean(title, maxLength: Self.maxTitleLength)
        guard !cleanTitle.isEmpty else {
            return .failure(.emptyTitle)
        }

        var builtPairs: [WordPair] = []
        for (index, row) in pairs.enumerated() {
            let civilian = Self.clean(row.civilianWord, maxLength: Self.maxWordLength)
            let impostor = Self.clean(row.impostorWord, maxLength: Self.maxWordLength)
            let hint = Self.clean(row.hint, maxLength: Self.maxHintLength)

            if civilian.isEmpty && impostor.isEmpty {
                continue
            }
            guard !civilian.isEmpty, !impostor.isEmpty else {
                return .failure(.incompletePair(position: index + 1))
            }
            builtPairs.append(
                WordPair(
                    civilianWord: civilian,
                    impostorWord: impostor,
                    hint: hint.isEmpty ? Self.fallbackHint : hint
                )
            )
        }

        guard builtPairs.count >= Self.minimumPairs else {
            return .failure(.notEnoughPairs(current: builtPairs.count, minimum: Self.minimumPairs))
        }

        let deck = WordDeck(
            id: "\(WordDeck.customIDPrefix)\(UUID().uuidString.lowercased())",
            title: cleanTitle,
            subtitle: "\(builtPairs.count) parejas creadas por ti",
            iconName: "square.and.pencil",
            pairs: builtPairs
        )
        return .success(deck)
    }

    private static func clean(_ raw: String, maxLength: Int) -> String {
        let collapsed = raw.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return String(collapsed.prefix(maxLength))
    }
}
