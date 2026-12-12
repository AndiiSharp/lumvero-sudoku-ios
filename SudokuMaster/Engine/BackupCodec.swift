import Foundation

// Cross-Platform-JSON-Backup, Format v6 (Android und iOS identisch):
//
// {
//  "schema":"sudoku-master-backup",
//  "schemaVersion":6,
//  "appVersion":"6.0",
//  "platform":"ios" | "android",
//  "exportedAt":"<ISO8601 UTC>",
//  "profile":{"points":<int>,"xp":<int>,"level":<int>},
//  "statistics":{"<key>":<long>},
//  "achievements":["<id>"],
//  "settings":{"<key>":"<string>"},
//  "currentGame": null ODER {"variant":"<id>","difficulty":"<id>",
//    "puzzle":"<Zeichen,0=leer>","solution":"<Zeichen>","values":"<Zeichen>",
//    "notes":"<kommagetrennt pro Zelle>","elapsedSeconds":<long>,
//    "mistakes":<int>,"hintsUsed":<int>}
// }
//
// Brett-Zeichen: '0' = leer, '1'–'9', bei Mega 16×16 zusätzlich 'A'–'G' (10–16).
// Notizen: ein Eintrag pro Zelle, Einträge durch ',' getrennt, jeder Eintrag ist
// die Aneinanderreihung der Kandidaten-Zeichen (leer = keine Notizen), z. B. ",13,,5,…".
// Schwierigkeits-IDs: beginner/easy/medium/hard/expert/grandmaster
// (beim Import werden auch "0"–"5" akzeptiert).
// Varianten-IDs: rawValues von SudokuVariant (classic, sudokuX, killer, hyper,
// jigsaw, antiKnight, antiKing, consecutive, greaterThan, mini6, mega16).
//
// Reiner Foundation-Code: läuft in der App (Xcode-Target) und in `swift test`.

public struct BackupProfile: Codable, Equatable {
    public var points: Int
    public var xp: Int
    public var level: Int
    public init(points: Int, xp: Int, level: Int) {
        self.points = points; self.xp = xp; self.level = level
    }
}

public struct BackupGame: Codable, Equatable {
    public var variant: String
    public var difficulty: String
    public var puzzle: String
    public var solution: String
    public var values: String
    public var notes: String
    public var elapsedSeconds: Int64
    public var mistakes: Int
    public var hintsUsed: Int
    public init(variant: String, difficulty: String, puzzle: String, solution: String,
                values: String, notes: String, elapsedSeconds: Int64, mistakes: Int, hintsUsed: Int) {
        self.variant = variant; self.difficulty = difficulty; self.puzzle = puzzle
        self.solution = solution; self.values = values; self.notes = notes
        self.elapsedSeconds = elapsedSeconds; self.mistakes = mistakes; self.hintsUsed = hintsUsed
    }
}

public struct BackupData: Equatable {
    public var schema: String
    public var schemaVersion: Int
    public var appVersion: String
    public var platform: String
    public var exportedAt: String
    public var profile: BackupProfile
    public var statistics: [String: Int64]
    public var achievements: [String]
    public var settings: [String: String]
    public var currentGame: BackupGame?

    public init(schema: String = BackupCodec.schemaName,
                schemaVersion: Int = BackupCodec.currentSchemaVersion,
                appVersion: String = "6.0",
                platform: String = "ios",
                exportedAt: String,
                profile: BackupProfile,
                statistics: [String: Int64] = [:],
                achievements: [String] = [],
                settings: [String: String] = [:],
                currentGame: BackupGame? = nil) {
        self.schema = schema; self.schemaVersion = schemaVersion
        self.appVersion = appVersion; self.platform = platform
        self.exportedAt = exportedAt; self.profile = profile
        self.statistics = statistics; self.achievements = achievements
        self.settings = settings; self.currentGame = currentGame
    }
}

extension BackupData: Codable {
    private enum CodingKeys: String, CodingKey {
        case schema, schemaVersion, appVersion, platform, exportedAt
        case profile, statistics, achievements, settings, currentGame
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schema = try c.decodeIfPresent(String.self, forKey: .schema) ?? ""
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 0
        appVersion = try c.decodeIfPresent(String.self, forKey: .appVersion) ?? ""
        platform = try c.decodeIfPresent(String.self, forKey: .platform) ?? ""
        exportedAt = try c.decodeIfPresent(String.self, forKey: .exportedAt) ?? ""
        profile = try c.decodeIfPresent(BackupProfile.self, forKey: .profile)
            ?? BackupProfile(points: 0, xp: 0, level: 1)
        statistics = try c.decodeIfPresent([String: Int64].self, forKey: .statistics) ?? [:]
        achievements = try c.decodeIfPresent([String].self, forKey: .achievements) ?? []
        settings = try c.decodeIfPresent([String: String].self, forKey: .settings) ?? [:]
        currentGame = try c.decodeIfPresent(BackupGame.self, forKey: .currentGame)
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(schema, forKey: .schema)
        try c.encode(schemaVersion, forKey: .schemaVersion)
        try c.encode(appVersion, forKey: .appVersion)
        try c.encode(platform, forKey: .platform)
        try c.encode(exportedAt, forKey: .exportedAt)
        try c.encode(profile, forKey: .profile)
        try c.encode(statistics, forKey: .statistics)
        try c.encode(achievements, forKey: .achievements)
        try c.encode(settings, forKey: .settings)
        // Spezifikation: currentGame ist null oder Objekt – Schlüssel immer schreiben.
        if let currentGame {
            try c.encode(currentGame, forKey: .currentGame)
        } else {
            try c.encodeNil(forKey: .currentGame)
        }
    }
}

public enum BackupError: Error, Equatable {
    case invalidJSON
    case wrongSchema(String)
    case unsupportedSchemaVersion(Int)
    case invalidBoard(String)
    case invalidNotes
    case unknownVariant(String)
    case unknownDifficulty(String)
}

public enum BackupCodec {
    public static let schemaName = "sudoku-master-backup"
    public static let currentSchemaVersion = 6

    // MARK: Kodieren / Dekodieren

    public static func encode(_ data: BackupData) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let raw = try encoder.encode(data)
        return String(decoding: raw, as: UTF8.self)
    }

    public static func decode(_ text: String) throws -> BackupData {
        guard let raw = text.data(using: .utf8),
              let data = try? JSONDecoder().decode(BackupData.self, from: raw) else {
            throw BackupError.invalidJSON
        }
        guard data.schema == schemaName else { throw BackupError.wrongSchema(data.schema) }
        guard data.schemaVersion >= 1, data.schemaVersion <= currentSchemaVersion else {
            throw BackupError.unsupportedSchemaVersion(data.schemaVersion)
        }
        if let game = data.currentGame { try validate(game: game) }
        return data
    }

    public static func validate(game: BackupGame) throws {
        guard SudokuVariant(rawValue: game.variant) != nil else {
            throw BackupError.unknownVariant(game.variant)
        }
        guard difficulty(fromID: game.difficulty) != nil else {
            throw BackupError.unknownDifficulty(game.difficulty)
        }
        let puzzle = try parseBoard(game.puzzle)
        let solution = try parseBoard(game.solution)
        let values = try parseBoard(game.values)
        guard puzzle.count == solution.count, puzzle.count == values.count else {
            throw BackupError.invalidBoard("Längen von puzzle/solution/values verschieden")
        }
        let size = boardSize(cellCount: puzzle.count)
        guard size == 6 || size == 9 || size == 16 else {
            throw BackupError.invalidBoard("Brettgröße \(puzzle.count) Zellen nicht unterstützt")
        }
        guard solution.allSatisfy({ $0 >= 1 && $0 <= size }) else {
            throw BackupError.invalidBoard("Lösung enthält leere oder ungültige Zellen")
        }
        for i in puzzle.indices where puzzle[i] != 0 {
            guard puzzle[i] == solution[i], values[i] == puzzle[i] else {
                throw BackupError.invalidBoard("Vorgabe widerspricht Lösung oder Werten")
            }
        }
        _ = try parseNotes(game.notes, cellCount: puzzle.count, size: size)
    }

    // MARK: Brett-Zeichen

    public static func boardSize(cellCount: Int) -> Int {
        let root = Int(Double(cellCount).squareRoot())
        return root * root == cellCount ? root : 0
    }

    public static func boardString(_ board: [Int]) -> String {
        board.map { value -> String in
            switch value {
            case 0: return "0"
            case 1...9: return String(value)
            case 10...16: return String(UnicodeScalar(UInt8(64 + value - 9)))  // 10 -> A … 16 -> G
            default: return "0"
            }
        }.joined()
    }

    public static func parseBoard(_ text: String) throws -> [Int] {
        var result: [Int] = []
        result.reserveCapacity(text.count)
        for character in text {
            switch character {
            case "0", ".": result.append(0)
            case "1"..."9": result.append(Int(String(character)) ?? 0)
            case "A"..."G": result.append(Int(character.unicodeScalars.first!.value) - 64 + 9)
            case "a"..."g": result.append(Int(character.unicodeScalars.first!.value) - 96 + 9)
            default: throw BackupError.invalidBoard("Ungültiges Zeichen '\(character)'")
            }
        }
        return result
    }

    // MARK: Notizen (kommagetrennt pro Zelle)

    public static func notesString(_ notes: [[Int]]) -> String {
        notes.map { cell in boardString(cell.sorted()) }.joined(separator: ",")
    }

    public static func parseNotes(_ text: String, cellCount: Int, size: Int) throws -> [[Int]] {
        if text.isEmpty { return Array(repeating: [], count: cellCount) }
        let parts = text.components(separatedBy: ",")
        guard parts.count == cellCount else { throw BackupError.invalidNotes }
        return try parts.map { part in
            let digits = try parseBoard(part)
            guard digits.allSatisfy({ $0 >= 1 && $0 <= size }) else { throw BackupError.invalidNotes }
            return Array(Set(digits)).sorted()
        }
    }

    // MARK: Schwierigkeits-IDs

    public static func difficultyID(_ difficulty: Difficulty) -> String {
        ["beginner", "easy", "medium", "hard", "expert", "grandmaster"][difficulty.rawValue]
    }

    public static func difficulty(fromID id: String) -> Difficulty? {
        switch id.lowercased() {
        case "beginner", "0": return .beginner
        case "easy", "1": return .easy
        case "medium", "2": return .medium
        case "hard", "3": return .hard
        case "expert", "4": return .expert
        case "grandmaster", "5": return .grandmaster
        default: return nil
        }
    }

    // MARK: Zeitstempel (ISO8601 UTC)

    public static func iso8601UTC(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter.string(from: date)
    }
}
