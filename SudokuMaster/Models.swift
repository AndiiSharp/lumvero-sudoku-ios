import SwiftUI

enum GameMode: String, CaseIterable, Codable, Identifiable {
    case classic, zen, timeAttack, hardcore, daily
    var id: String { rawValue }
    var name: String {
        switch self {
        case .classic: return "Klassisch"
        case .zen: return "Zen"
        case .timeAttack: return "Zeitangriff"
        case .hardcore: return "Hardcore"
        case .daily: return "Tägliche Challenge"
        }
    }
    var detail: String {
        switch self {
        case .classic: return "Entspannt spielen, Fehlerlimit einstellbar."
        case .zen: return "Kein Timer-Druck, keine Fehlergrenze."
        case .timeAttack: return "Gegen die Uhr – jede richtige Zahl gibt Zeit."
        case .hardcore: return "Ein Fehler und das Spiel ist vorbei."
        case .daily: return "Jeden Tag ein neues Rätsel für alle."
        }
    }
    var color: Color {
        switch self {
        case .classic: return .blue
        case .zen: return .green
        case .timeAttack: return .orange
        case .hardcore: return .red
        case .daily: return .purple
        }
    }
}

struct ThemePalette: Identifiable {
    let id: String
    let name: String
    let background: Color
    let surface: Color
    let text: Color
    let accent: Color
    let given: Color
    let entry: Color
    let backgroundImage: String?
}

enum Themes {
    static let all: [ThemePalette] = [
        .init(id: "oled", name: "OLED Deep Black", background: .black, surface: Color(white: 0.10),
              text: .white, accent: .cyan, given: .white, entry: .cyan, backgroundImage: "amoled"),
        .init(id: "midnight", name: "Midnight Slate", background: Color(red: 0.07, green: 0.09, blue: 0.16),
              surface: Color(red: 0.13, green: 0.16, blue: 0.26), text: .white, accent: .indigo,
              given: .white, entry: Color(red: 0.65, green: 0.75, blue: 1), backgroundImage: "mitternacht"),
        .init(id: "paper", name: "Warm Paper", background: Color(red: 0.96, green: 0.92, blue: 0.84),
              surface: .white, text: Color(red: 0.16, green: 0.12, blue: 0.08), accent: .brown,
              given: Color(red: 0.16, green: 0.12, blue: 0.08), entry: Color(red: 0.45, green: 0.25, blue: 0.10),
              backgroundImage: "papier"),
        .init(id: "nordic", name: "Nordic Ice", background: Color(red: 0.88, green: 0.93, blue: 0.97),
              surface: .white, text: Color(red: 0.08, green: 0.16, blue: 0.24), accent: .teal,
              given: Color(red: 0.08, green: 0.16, blue: 0.24), entry: .teal, backgroundImage: nil),
        .init(id: "ocean", name: "Ozean", background: Color(red: 0.02, green: 0.16, blue: 0.28),
              surface: Color(red: 0.05, green: 0.24, blue: 0.40), text: .white, accent: .mint,
              given: .white, entry: .mint, backgroundImage: "ozean"),
        .init(id: "forest", name: "Matcha Forest", background: Color(red: 0.08, green: 0.18, blue: 0.12),
              surface: Color(red: 0.13, green: 0.28, blue: 0.19), text: .white, accent: .green,
              given: .white, entry: Color(red: 0.65, green: 0.95, blue: 0.70), backgroundImage: "wald"),
        .init(id: "neon", name: "Cyberpunk Neon", background: Color(red: 0.05, green: 0.02, blue: 0.12),
              surface: Color(red: 0.12, green: 0.05, blue: 0.24), text: .white, accent: .pink,
              given: .white, entry: .pink, backgroundImage: "neon"),
        .init(id: "sakura", name: "Sakura", background: Color(red: 0.99, green: 0.92, blue: 0.94),
              surface: .white, text: Color(red: 0.30, green: 0.10, blue: 0.16), accent: .pink,
              given: Color(red: 0.30, green: 0.10, blue: 0.16), entry: Color(red: 0.80, green: 0.20, blue: 0.40),
              backgroundImage: "sakura"),
        .init(id: "sunset", name: "Sonnenuntergang", background: Color(red: 0.22, green: 0.10, blue: 0.16),
              surface: Color(red: 0.34, green: 0.16, blue: 0.22), text: .white, accent: .orange,
              given: .white, entry: Color(red: 1, green: 0.75, blue: 0.45), backgroundImage: "sonnenuntergang"),
        .init(id: "contrast", name: "High Contrast", background: .white, surface: Color(white: 0.94),
              text: .black, accent: .black, given: .black, entry: .blue, backgroundImage: nil),
        // Exklusives Shop-Theme (per Punkte-Shop freischaltbar, siehe Shop in V6Logic.swift)
        .init(id: "aurora", name: "Aurora", background: Color(red: 0.03, green: 0.10, blue: 0.14),
              surface: Color(red: 0.06, green: 0.20, blue: 0.24), text: .white, accent: .mint,
              given: .white, entry: Color(red: 0.55, green: 1, blue: 0.80), backgroundImage: nil),
    ]
    static func by(id: String) -> ThemePalette { all.first { $0.id == id } ?? all[1] }
}

struct Stats: Codable {
    var played = 0
    var won = 0
    var points = 0
    var xp = 0
    var bestTimes: [String: Int] = [:]     // "variante-grad" -> Sekunden
    var currentStreak = 0
    var longestStreak = 0
    var lastDailyDay: String = ""
    var dailyDone: [String] = []
    var campaignDone: [Int] = []
    var unlockedAchievements: [String] = []
    var history: [String] = []
    var level: Int { min(100, 1 + xp / 500) }
    var rankTitle: String {
        switch level {
        case 1..<5: return "Zahlen-Novize"
        case 5..<15: return "Logik-Scout"
        case 15..<30: return "Raster-Stratege"
        case 30..<50: return "Sudoku-Meister"
        case 50..<80: return "Großmeister"
        default: return "Sudoku-Orakel"
        }
    }
}

struct Achievement: Identifiable {
    let id: String; let name: String; let detail: String; let icon: String
}

enum Content {
    static let achievements: [Achievement] = [
        .init(id: "first_win", name: "Erster Sieg", detail: "Löse dein erstes Rätsel.", icon: "trophy.fill"),
        .init(id: "wins_10", name: "Auf dem Weg", detail: "10 Rätsel gelöst.", icon: "medal.fill"),
        .init(id: "wins_50", name: "Halbhundert", detail: "50 Rätsel gelöst.", icon: "medal.fill"),
        .init(id: "wins_100", name: "Hundert!", detail: "100 Rätsel gelöst.", icon: "crown.fill"),
        .init(id: "flawless", name: "Fehlerfrei", detail: "Ein Rätsel ohne Fehler lösen.", icon: "checkmark.seal.fill"),
        .init(id: "no_hints", name: "Ohne Hilfe", detail: "Ein Rätsel ohne Hinweise lösen.", icon: "brain.head.profile"),
        .init(id: "daily_7", name: "Eine Woche Daily", detail: "7 tägliche Challenges lösen.", icon: "calendar.badge.checkmark"),
        .init(id: "streak_7", name: "Serie läuft", detail: "7 Siege in Folge.", icon: "flame.fill"),
        .init(id: "variant_explorer", name: "Varianten-Entdecker", detail: "Eine Variante abseits von Klassisch gewinnen.", icon: "map.fill"),
        .init(id: "grandmaster", name: "Großmeister-Bezwinger", detail: "Ein Großmeister-Rätsel lösen.", icon: "graduationcap.fill"),
        .init(id: "speed", name: "Blitzschnell", detail: "Ein Rätsel unter 3 Minuten lösen.", icon: "bolt.fill"),
        .init(id: "night_owl", name: "Nachteule", detail: "Ein Rätsel nach Mitternacht lösen.", icon: "moon.stars.fill"),
        .init(id: "minimalist", name: "Minimalist", detail: "Ohne eine einzige Notiz gewinnen.", icon: "leaf.fill"),
        .init(id: "comeback", name: "Comeback", detail: "Mit 2 Fehlern noch gewinnen.", icon: "arrow.uturn.up.circle.fill"),
        .init(id: "weekend", name: "Wochenend-Krieger", detail: "Samstag und Sonntag je ein Rätsel gewinnen.", icon: "sun.max.fill"),
        .init(id: "campaign_10", name: "Kampagnen-Start", detail: "10 Kampagnen-Level schaffen.", icon: "flag.fill"),
        .init(id: "triple_clear", name: "Triple-Clear", detail: "Zeile, Spalte und Block mit einem Zug vervollständigen.", icon: "sparkles"),
        .init(id: "boss_slayer", name: "Boss-Bezwinger", detail: "Den Sonntags-Boss besiegen.", icon: "crown.fill"),
        .init(id: "treasure_first", name: "Schatzsucher", detail: "Die erste tägliche Schatztruhe öffnen.", icon: "shippingbox.fill"),
        .init(id: "shop_first", name: "Erster Einkauf", detail: "Etwas im Punkte-Shop kaufen.", icon: "cart.fill"),
        .init(id: "duo_win", name: "Duo-Sieger", detail: "Ein 2-Spieler-Spiel zu Ende spielen.", icon: "person.2.fill"),
    ]

    struct Lesson: Identifiable {
        let id: String; let title: String; let level: String; let text: String; let image: String?
        /// Schematisches 9×9-Diagramm: 'X' = Technik-Felder, 'o' = Streich-Kandidaten, '.' = leer.
        var diagram: [String]? = nil
    }
    static let lessons: [Lesson] = [
        .init(id: "naked_single", title: "Naked Single", level: "Grundlagen",
              text: "Bleibt in einem Feld nur ein einziger Kandidat übrig, muss er dort stehen. Alle anderen Zahlen kommen in Zeile, Spalte oder Block schon vor.",
              image: "naked_single"),
        .init(id: "hidden_single", title: "Hidden Single", level: "Grundlagen",
              text: "Kann eine Zahl in einer Zeile, Spalte oder einem Block nur noch an einer Stelle stehen, gehört sie genau dorthin – auch wenn das Feld noch andere Kandidaten hat.",
              image: "hidden_single"),
        .init(id: "naked_pair", title: "Naked Pair", level: "Fortgeschritten",
              text: "Enthalten zwei Felder einer Einheit beide nur dieselben zwei Kandidaten, kannst du diese Zahlen in allen anderen Feldern der Einheit streichen.",
              image: "naked_pair"),
        .init(id: "hidden_pair", title: "Hidden Pair", level: "Fortgeschritten",
              text: "Passen zwei Zahlen in einer Einheit nur in dieselben zwei Felder, kannst du dort alle anderen Kandidaten streichen.",
              image: "hidden_pair"),
        .init(id: "pointing_pair", title: "Pointing Pair", level: "Fortgeschritten",
              text: "Liegt eine Zahl in einem Block nur in einer Zeile oder Spalte, kannst du sie in dieser Linie außerhalb des Blocks streichen.",
              image: "pointing_pair"),
        .init(id: "box_line", title: "Box/Line-Reduktion", level: "Experten",
              text: "Kann eine Zahl in einer Zeile nur innerhalb eines Blocks stehen, streiche sie in den übrigen Feldern dieses Blocks.",
              image: "box_line"),
        .init(id: "x_wing", title: "X-Wing", level: "Experten",
              text: "Bildet eine Zahl in zwei Zeilen je ein Paar in denselben Spalten, kannst du sie in diesen Spalten überall sonst streichen. Der Coach erkennt X-Wings automatisch.",
              image: "x_wing",
              diagram: [".........", ".X.....X.", ".o.....o.", ".o.....o.", ".........", ".o.....o.", ".........", ".X.....X.", "........."]),
        .init(id: "swordfish", title: "Swordfish", level: "Meister",
              text: "Die Erweiterung des X-Wing auf drei Zeilen und drei Spalten – eine der elegantesten Techniken für schwere Rätsel. Der Coach erkennt Swordfish-Muster automatisch.",
              image: "swordfish",
              diagram: [".........", ".X..X....", "..o..o...", ".........", ".X...X...", "..o..o...", ".........", "..X.X....", "........."]),
        .init(id: "naked_triple", title: "Naked Triple", level: "Fortgeschritten",
              text: "Teilen sich drei Felder einer Einheit zusammen nur drei Kandidaten (z. B. {1,2}, {2,3} und {1,3}), müssen diese drei Zahlen in diesen Feldern stehen. Streiche sie in allen anderen Feldern der Einheit. Der Coach erkennt Naked Triples automatisch.",
              image: nil,
              diagram: ["XXXooo...", ".........", ".........", ".........", ".........", ".........", ".........", ".........", "........."]),
        .init(id: "hidden_triple", title: "Hidden Triple", level: "Experten",
              text: "Passen drei Zahlen in einer Einheit nur in dieselben drei Felder, kannst du dort alle anderen Kandidaten streichen – auch wenn die drei Felder noch weitere Zahlen zeigen. Der Coach erkennt Hidden Triples automatisch.",
              image: nil,
              diagram: ["XXX......", ".........", ".........", ".........", ".........", ".........", ".........", ".........", "........."]),
        .init(id: "y_wing", title: "Y-Wing", level: "Experten",
              text: "Ein Drehpunkt-Feld enthält {A,B}. Zwei Flügel-Felder, die den Drehpunkt sehen, enthalten {A,C} und {B,C}. Egal, was im Drehpunkt steht: Einer der Flügel wird C. Darum kannst du C in jedem Feld streichen, das beide Flügel sieht (im Diagramm das o-Feld). Der Coach erkennt Y-Wings automatisch.",
              image: nil,
              diagram: [".........", ".o..X....", ".........", ".........", ".X..X....", ".........", ".........", ".........", "........."]),
        .init(id: "xy_chain", title: "XY-Chain", level: "Meister",
              text: "Eine Kette aus Feldern mit je zwei Kandidaten, bei der benachbarte Felder einen Kandidaten teilen: {A,B}–{B,C}–{C,D}–…–{Z,A}. Steht am Anfang nicht A, folgt über die Kette, dass am Ende A stehen muss – in jedem Fall ist A in Feldern ausgeschlossen, die beide Enden der Kette sehen. Ehrlich: Der Coach erkennt XY-Chains noch nicht automatisch; die Technik ist hier als Lernstoff erklärt.",
              image: nil,
              diagram: ["X...o...X", ".........", ".X.......", ".........", "..X......", ".........", "...X.....", ".........", "....X...."]),
    ]

    static let tips: [String] = [
        "Tipp: Beginne mit den Zahlen, die schon am häufigsten auf dem Brett stehen.",
        "Tipp: Notizen sind kein Eingeständnis von Schwäche – sie sind das Werkzeug der Meister.",
        "Fakt: Ein korrektes Sudoku hat immer genau eine Lösung.",
        "Tipp: Prüfe nach jedem Eintrag kurz Zeile, Spalte und Block auf neue Singles.",
        "Fakt: Es gibt über 6,67 Trillionen mögliche Sudoku-Lösungsgitter.",
        "Tipp: Bei Killer-Käfigen helfen Summen-Kombinationen wie 17 aus 2 Feldern = 8+9.",
    ]
}
