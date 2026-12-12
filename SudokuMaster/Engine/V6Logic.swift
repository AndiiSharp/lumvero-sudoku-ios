import Foundation

// Reine v6.0-Logik (nur Foundation): Layout-Studio, Ziffernblock, Smart-Assist,
// Punkte-Shop, Schatztruhe, Sonntags-Boss, Flow-/Triple-Clear-Wertung, 2-Spieler.
// Wird von der SwiftUI-App genutzt und per `swift test` echt getestet.

// MARK: - Layout-Studio

public enum LayoutStyle: String, CaseIterable, Codable, Identifiable {
    case modern, zen, cockpit, newspaper
    public var id: String { rawValue }
    public var name: String {
        switch self {
        case .modern: return "Modern Flagship"
        case .zen: return "Ultra-Minimalist Zen"
        case .cockpit: return "Pro-Speedrunner Cockpit"
        case .newspaper: return "Classic Newspaper"
        }
    }
    public var detail: String {
        switch self {
        case .modern: return "Das ausgewogene Flaggschiff-Layout mit allen Infos und Werkzeugen."
        case .zen: return "Maximales Brett, dünne Linien, nur die nötigsten Bedienelemente."
        case .cockpit: return "Alle Werkzeuge im Daumenbereich unter dem Ziffernblock – für Speedruns."
        case .newspaper: return "Papier-Optik mit Serifenschrift und Bleistift-Look wie in der Zeitung."
        }
    }
}

// MARK: - Ziffernblock-Layout

public enum NumberPadLayout: String, CaseIterable, Codable, Identifiable {
    case oneRow, twoRows, grid
    public var id: String { rawValue }
    public var name: String {
        switch self {
        case .oneRow: return "1 Reihe"
        case .twoRows: return "2 Reihen kompakt"
        case .grid: return "3×3 klassisch"
        }
    }
    /// Spaltenzahl des Ziffernblocks für eine Brettgröße (6, 9 oder 16).
    public func columns(size: Int) -> Int {
        switch self {
        case .oneRow: return size == 16 ? 8 : size          // Mega: 2×8 statt 1×16 (unlesbar)
        case .twoRows: return (size + 1) / 2                 // 9 -> 5+4, 6 -> 3+3, 16 -> 8+8
        case .grid: return size == 16 ? 4 : 3                // 9 -> 3×3, 6 -> 3×2, 16 -> 4×4
        }
    }
}

// MARK: - Smart-Assist-Stufen

public enum AssistLevel: String, CaseIterable, Codable, Identifiable {
    case purist, balanced, comfort
    public var id: String { rawValue }
    public var name: String {
        switch self {
        case .purist: return "Purist"
        case .balanced: return "Ausgewogen"
        case .comfort: return "Komfort-Flow"
        }
    }
    public var detail: String {
        switch self {
        case .purist:
            return "Keine Automatik: Notizen bleiben stehen, Fehler bleiben stehen, kein Auto-Fokus, kein Ziffern-Lock."
        case .balanced:
            return "Notizen werden automatisch bereinigt, Ziffern-Lock ist erlaubt, Auto-Fokus folgt deiner Einstellung. Fehler bleiben stehen."
        case .comfort:
            return "Alles an: Notiz-Bereinigung, falsche Zahlen verschwinden nach 1 Sekunde, Auto-Fokus springt weiter, Ziffern-Lock erlaubt."
        }
    }
    /// Eingetragene Zahl aus den Notizen der Nachbarfelder entfernen.
    public var autoNoteCleanup: Bool { self != .purist }
    /// Falsche Zahl nach 1 Sekunde automatisch löschen.
    public var autoErrorClear: Bool { self == .comfort }
    /// Ziffern-Lock (Doppeltipp auf eine Zahl) erlaubt.
    public var digitLockAllowed: Bool { self != .purist }
    /// Auto-Fokus: Purist nie, Komfort immer, Ausgewogen nach Nutzer-Schalter.
    public func autoFocus(userToggle: Bool) -> Bool {
        switch self {
        case .purist: return false
        case .balanced: return userToggle
        case .comfort: return true
        }
    }
}

// MARK: - Punkte-Shop

public struct ShopItem: Identifiable, Equatable {
    public let id: String
    public let name: String
    public let detail: String
    public let price: Int
    public let icon: String
    /// Einmalig kaufbar (z. B. Theme) statt Verbrauchsgut.
    public let oneTime: Bool
    public init(id: String, name: String, detail: String, price: Int, icon: String, oneTime: Bool) {
        self.id = id; self.name = name; self.detail = detail
        self.price = price; self.icon = icon; self.oneTime = oneTime
    }
}

public enum Shop {
    public static let items: [ShopItem] = [
        ShopItem(id: "hint_vouchers", name: "Hinweis-Gutscheine ×3",
                 detail: "Die nächsten 3 angewandten Hinweise zählen nicht als Hinweis.",
                 price: 200, icon: "lightbulb.fill", oneTime: false),
        ShopItem(id: "mistake_shield", name: "Fehler-Schutzschild",
                 detail: "Der nächste Fehler zählt nicht gegen das Fehlerlimit.",
                 price: 300, icon: "shield.fill", oneTime: false),
        ShopItem(id: "xp_boost", name: "XP-Boost +250",
                 detail: "Sofort 250 XP aufs Level-Konto.",
                 price: 500, icon: "bolt.fill", oneTime: false),
        ShopItem(id: "theme_aurora", name: "Theme: Aurora",
                 detail: "Schaltet das exklusive Aurora-Design frei.",
                 price: 800, icon: "sparkles", oneTime: true),
    ]
    public static func item(id: String) -> ShopItem? { items.first { $0.id == id } }

    public enum PurchaseResult: Equatable {
        case success(newPoints: Int)
        case notEnoughPoints
        case alreadyOwned
        case unknownItem
    }

    /// Reine Kauf-Logik: Anzeige-Preis = abgebuchter Preis, nie negativer Punktestand.
    public static func purchase(itemID: String, points: Int, ownedOneTimeItems: Set<String>) -> PurchaseResult {
        guard let item = item(id: itemID) else { return .unknownItem }
        if item.oneTime && ownedOneTimeItems.contains(itemID) { return .alreadyOwned }
        guard points >= item.price else { return .notEnoughPoints }
        return .success(newPoints: points - item.price)
    }
}

// MARK: - Tägliche Schatztruhe

public enum TreasureChest {
    /// Deterministische Belohnung pro Tag (gleicher Tag = gleiche Belohnung).
    /// Punkte 50–200 in 10er-Schritten, an ca. jedem 4. Tag zusätzlich 1 Hinweis-Gutschein.
    public static func reward(dayKey: String) -> (points: Int, hintVouchers: Int) {
        var hash: UInt64 = 1469598103934665603
        for byte in dayKey.utf8 { hash = (hash ^ UInt64(byte)) &* 1099511628211 }
        let points = 50 + Int(hash % 16) * 10
        let vouchers = (hash / 16) % 4 == 0 ? 1 : 0
        return (points, vouchers)
    }
    public static func canClaim(lastClaimDay: String, today: String) -> Bool {
        lastClaimDay != today
    }
}

// MARK: - Sonntags-Boss

public enum SundayBoss {
    public static let bonusPoints = 200
    /// Calendar-Wochentag: 1 = Sonntag … 7 = Samstag.
    public static func isBossDay(weekday: Int) -> Bool { weekday == 1 }
    /// Boss-Variante rotiert wöchentlich (nie Mini/Mega, damit das Brett klassisch bleibt).
    public static func variant(weekOfYear: Int) -> SudokuVariant {
        let rotation: [SudokuVariant] = [.classic, .sudokuX, .killer, .hyper, .jigsaw,
                                         .antiKnight, .antiKing, .consecutive, .greaterThan]
        let index = ((weekOfYear % rotation.count) + rotation.count) % rotation.count
        return rotation[index]
    }
}

// MARK: - Flow- & Triple-Clear-Wertung

public enum FlowScoring {
    public static let tripleClearBonus = 150
    public static let doubleClearBonus = 50

    /// Wie viele der drei Einheiten (Zeile, Spalte, Region) der Zelle sind
    /// nach dem Zug vollständig und korrekt gefüllt? 3 = Triple-Clear.
    public static func completedUnitCount(board: [Int], solution: [Int], size: Int,
                                          regions: [Int], cell: Int) -> Int {
        guard board.count == size * size, solution.count == size * size,
              regions.count == size * size, cell >= 0, cell < size * size else { return 0 }
        let row = cell / size, col = cell % size
        func complete(_ cells: [Int]) -> Bool {
            cells.allSatisfy { board[$0] != 0 && board[$0] == solution[$0] }
        }
        var count = 0
        if complete((0..<size).map { row * size + $0 }) { count += 1 }
        if complete((0..<size).map { $0 * size + col }) { count += 1 }
        if complete((0..<(size * size)).filter { regions[$0] == regions[cell] }) { count += 1 }
        return count
    }

    public static func clearBonus(completedUnits: Int) -> Int {
        switch completedUnits {
        case 3: return tripleClearBonus
        case 2: return doubleClearBonus
        default: return 0
        }
    }

    /// Punkte für einen Sieg. Anzeige und Gutschrift nutzen exakt diesen Wert.
    public static func winPoints(flowMultiplier: Int, mistakes: Int, bonus: Int) -> Int {
        100 + flowMultiplier * 10 + (mistakes == 0 ? 50 : 0) + bonus
    }
}

// MARK: - 2-Spieler Pass-&-Play

public enum TwoPlayerScoring {
    public static let correctPoints = 10
    public static let wrongPoints = -5
    /// Gewinner-Index (0/1) oder nil bei Gleichstand.
    public static func winner(scores: [Int]) -> Int? {
        guard scores.count == 2, scores[0] != scores[1] else { return nil }
        return scores[0] > scores[1] ? 0 : 1
    }
    public static func nextPlayer(_ current: Int) -> Int { current == 0 ? 1 : 0 }
}
