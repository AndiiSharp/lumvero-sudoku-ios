import SwiftUI
import UniformTypeIdentifiers

struct CampaignView: View {
    @EnvironmentObject var game: GameViewModel
    @Binding var tab: Int

    var body: some View {
        List {
            Section {
                Text("120 Level, alle 10 ein Boss-Rätsel. Geschafft: \(game.stats.campaignDone.count)/120")
                    .font(.subheadline).foregroundStyle(.secondary)
                ProgressView(value: Double(game.stats.campaignDone.count), total: 120)
            }
            ForEach(1...120, id: \.self) { level in
                let done = game.stats.campaignDone.contains(level)
                let unlocked = level == 1 || game.stats.campaignDone.contains(level - 1) || done
                Button {
                    let difficulty = Difficulty(rawValue: min(5, (level - 1) / 20)) ?? .medium
                    game.newGame(variant: .classic, difficulty: difficulty, mode: .classic,
                                 seed: UInt64(level * 7919), campaignLevel: level)
                    tab = 0
                } label: {
                    HStack {
                        Image(systemName: done ? "checkmark.circle.fill" : (level % 10 == 0 ? "crown.fill" : "circle"))
                            .foregroundStyle(done ? .green : (level % 10 == 0 ? .orange : .secondary))
                        Text(level % 10 == 0 ? "Level \(level) · Boss" : "Level \(level)")
                        Spacer()
                        Text(Difficulty(rawValue: min(5, (level - 1) / 20))?.name ?? "")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .disabled(!unlocked)
            }
        }
        .navigationTitle("Kampagne")
    }
}

struct StatsView: View {
    @EnvironmentObject var game: GameViewModel
    var body: some View {
        List {
            Section("Übersicht") {
                statRow("Gespielt", "\(game.stats.played)")
                statRow("Gewonnen", "\(game.stats.won)")
                statRow("Siegesquote", game.stats.played > 0
                        ? "\(Int(Double(game.stats.won) / Double(game.stats.played) * 100)) %" : "–")
                statRow("Punkte", "\(game.stats.points)")
                statRow("Level", "\(game.stats.level) · \(game.stats.rankTitle)")
                statRow("Aktuelle Serie", "\(game.stats.currentStreak)")
                statRow("Längste Serie", "\(game.stats.longestStreak)")
                statRow("Daily gelöst", "\(game.stats.dailyDone.count)")
                statRow("Hinweis-Gutscheine", "\(game.hintVouchers)")
                statRow("Fehler-Schutzschilde", "\(game.mistakeShields)")
            }
            if !game.stats.bestTimes.isEmpty {
                Section("Bestzeiten") {
                    ForEach(game.stats.bestTimes.sorted(by: { $0.key < $1.key }), id: \.key) { entry in
                        statRow(entry.key, GameViewModel.timeString(entry.value))
                    }
                }
            }
            Section("Erfolge (\(game.stats.unlockedAchievements.count)/\(Content.achievements.count))") {
                ForEach(Content.achievements) { achievement in
                    let unlocked = game.stats.unlockedAchievements.contains(achievement.id)
                    HStack {
                        Image(systemName: achievement.icon)
                            .foregroundStyle(unlocked ? .orange : .secondary)
                        VStack(alignment: .leading) {
                            Text(achievement.name).font(.subheadline.weight(.semibold))
                            Text(achievement.detail).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if unlocked { Image(systemName: "checkmark.seal.fill").foregroundStyle(.green) }
                    }
                    .opacity(unlocked ? 1 : 0.55)
                }
            }
            if !game.stats.history.isEmpty {
                Section("Verlauf") {
                    ForEach(game.stats.history.indices, id: \.self) { i in
                        Text(game.stats.history[i]).font(.subheadline)
                    }
                }
            }
        }
        .navigationTitle("Statistik")
    }
    private func statRow(_ title: String, _ value: String) -> some View {
        HStack { Text(title); Spacer(); Text(value).foregroundStyle(.secondary) }
    }
}

struct ProfileView: View {
    @EnvironmentObject var game: GameViewModel
    @State private var shopMessage: String? = nil
    var body: some View {
        Form {
            Section("Spieler") {
                TextField("Name", text: $game.playerName)
                HStack {
                    Image(systemName: "person.crop.circle.fill").font(.largeTitle)
                    VStack(alignment: .leading) {
                        Text(game.playerName).font(.headline)
                        Text("Level \(game.stats.level) · \(game.stats.rankTitle)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                ProgressView(value: Double(game.stats.xp % 500), total: 500)
                Text("\(game.stats.xp % 500)/500 XP bis Level \(min(100, game.stats.level + 1))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Design") {
                ForEach(Themes.all) { theme in
                    let locked = theme.id == "aurora" && !game.ownedOneTimeItems.contains("theme_aurora")
                    Button {
                        if locked {
                            shopMessage = game.buy(itemID: "theme_aurora")
                        } else {
                            game.themeID = theme.id
                        }
                    } label: {
                        HStack {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(theme.background)
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(.gray.opacity(0.4)))
                                .frame(width: 36, height: 36)
                            Text(theme.name).foregroundStyle(.primary)
                            Spacer()
                            if locked {
                                Label("\(Shop.item(id: "theme_aurora")?.price ?? 800) Punkte",
                                      systemImage: "lock.fill")
                                    .font(.caption).foregroundStyle(.secondary)
                            } else if game.themeID == theme.id {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            }
            Section("Punkte-Shop (\(game.stats.points) Punkte)") {
                ForEach(Shop.items) { item in
                    let owned = item.oneTime && game.ownedOneTimeItems.contains(item.id)
                    Button {
                        shopMessage = game.buy(itemID: item.id)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: item.icon).foregroundStyle(.orange)
                            VStack(alignment: .leading) {
                                Text(item.name).foregroundStyle(.primary)
                                Text(item.detail).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(owned ? "Freigeschaltet" : "\(item.price) P")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(owned ? .green : .orange)
                        }
                    }
                    .disabled(owned)
                }
                if let shopMessage {
                    Text(shopMessage).font(.footnote).foregroundStyle(.secondary)
                }
            }
            Section("Tägliche Schatztruhe") {
                if game.treasureAvailable {
                    Button {
                        shopMessage = game.claimTreasure()
                    } label: {
                        Label("Schatztruhe öffnen", systemImage: "shippingbox.fill")
                            .font(.headline)
                    }
                } else {
                    Label("Heute schon geöffnet – morgen gibt es eine neue Truhe.",
                          systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
            Section {
                NavigationLink("Einstellungen") { SettingsView() }
                NavigationLink("Akademie") { AcademyView() }
            }
        }
        .navigationTitle("Profil & Shop")
    }
}

struct AcademyView: View {
    var body: some View {
        List(Content.lessons) { lesson in
            NavigationLink {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(lesson.level).font(.caption.bold()).foregroundStyle(.secondary)
                        if let image = lesson.image,
                           let path = Bundle.main.path(forResource: image, ofType: "png", inDirectory: "Academy")
                            ?? Bundle.main.path(forResource: image, ofType: "png"),
                           let uiImage = UIImage(contentsOfFile: path) {
                            Image(uiImage: uiImage).resizable().scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        if let diagram = lesson.diagram {
                            LessonDiagram(rows: diagram)
                        }
                        Text(lesson.text).font(.body)
                    }
                    .padding()
                }
                .navigationTitle(lesson.title)
            } label: {
                VStack(alignment: .leading) {
                    Text(lesson.title).font(.headline)
                    Text(lesson.level).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Akademie")
    }
}

struct SettingsView: View {
    @EnvironmentObject var game: GameViewModel
    var body: some View {
        Form {
            Section("Layout-Studio") {
                ForEach(LayoutStyle.allCases) { layout in
                    Button {
                        game.layoutStyle = layout
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(layout.name).foregroundStyle(.primary)
                                Text(layout.detail).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if game.layoutStyle == layout { Image(systemName: "checkmark") }
                        }
                    }
                }
            }
            Section("Ziffernblock") {
                Picker("Anordnung", selection: $game.numberPadLayout) {
                    ForEach(NumberPadLayout.allCases) { pad in Text(pad.name).tag(pad) }
                }
                .pickerStyle(.segmented)
            }
            Section("Smart-Assist") {
                Picker("Stufe", selection: $game.assistLevel) {
                    ForEach(AssistLevel.allCases) { level in Text(level.name).tag(level) }
                }
                .pickerStyle(.segmented)
                Text(game.assistLevel.detail)
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("Spielablauf") {
                Toggle("Auto-Fokus-Sprung (Stufe Ausgewogen)", isOn: $game.autoFocus)
                Toggle("Fehlerlimit (3) im Klassik-Modus", isOn: $game.errorLimitOn)
            }
            Section("Optik") {
                Picker("Design", selection: $game.themeID) {
                    ForEach(Themes.all.filter { $0.id != "aurora" || game.ownedOneTimeItems.contains("theme_aurora") }) { theme in
                        Text(theme.name).tag(theme.id)
                    }
                }
            }
            Section("Sound & Haptik") {
                Toggle("Sounds", isOn: $game.soundOn)
                    .onChange(of: game.soundOn) { _, value in AudioManager.shared.soundEnabled = value }
                Toggle("Musik", isOn: $game.musicOn)
                    .onChange(of: game.musicOn) { _, value in
                        AudioManager.shared.musicEnabled = value
                        if value { AudioManager.shared.startMusic() } else { AudioManager.shared.stopMusic() }
                    }
                Toggle("Haptik", isOn: $game.hapticsOn)
            }
            Section("Daten") {
                NavigationLink("Backup (Export / Import)") { BackupView() }
                NavigationLink("Neu in 6.1") { ChangelogView() }
            }
            Section("Über") {
                Text("Lumvero Sudoku 6.1 · Komplett offline, keine Werbung, kein Tracking, keine Accounts.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Einstellungen")
    }
}

struct ToolsView: View {
    @EnvironmentObject var game: GameViewModel
    @State private var importText = ""
    @State private var importMessage: String? = nil

    var body: some View {
        Form {
            Section("Rätsel importieren (81 Zeichen)") {
                TextField("z. B. 003020600…", text: $importText)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                Button("Prüfen und spielen") { importPuzzle() }
                if let importMessage {
                    Text(importMessage).font(.footnote).foregroundStyle(.secondary)
                }
            }
            Section("Export") {
                if let puzzle = game.puzzle {
                    let code = puzzle.givens.map(String.init).joined()
                    ShareLink(item: code) {
                        Label("Aktuelles Rätsel teilen", systemImage: "square.and.arrow.up")
                    }
                    Text(code).font(.caption.monospaced()).textSelection(.enabled)
                } else {
                    Text("Kein aktives Rätsel.").foregroundStyle(.secondary)
                }
            }
            Section("Hilfe") {
                NavigationLink("Akademie") { AcademyView() }
                Text("Steuerung: Feld antippen, dann Zahl wählen. Doppeltipp auf eine Zahl sperrt sie für Mehrfach-Einträge. Notizen-Modus über die Werkzeugleiste.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Werkzeuge")
    }

    private func importPuzzle() {
        let digits = importText.filter { $0.isNumber || $0 == "." }
        guard digits.count == 81 else {
            importMessage = "Bitte genau 81 Zeichen eingeben (0 oder . für leer)."
            return
        }
        let board = digits.map { $0 == "." ? 0 : Int(String($0)) ?? 0 }
        let regions = SudokuEngine.defaultRegions(size: 9)
        let result = SudokuEngine.solve(board: board, variant: .classic, size: 9, regions: regions, limit: 2)
        guard result.count == 1, let solution = result.solution else {
            importMessage = result.count == 0
                ? "Dieses Rätsel hat keine Lösung."
                : "Dieses Rätsel hat mehrere Lösungen und ist nicht eindeutig."
            return
        }
        let puzzle = Puzzle(variant: .classic, difficulty: .medium, size: 9, givens: board,
                            solution: solution, regions: regions, cages: [], marks: [], seed: 0)
        game.puzzle = puzzle
        game.board = board
        game.notes = Array(repeating: [], count: 81)
        game.mistakes = 0; game.seconds = 0; game.finished = false; game.gameOver = false
        game.twoPlayer = false; game.isBossGame = false; game.bonusPoints = 0; game.hintsUsed = 0
        importMessage = "Rätsel geladen – viel Spaß!"
    }
}


/// Schematisches 9×9-Diagramm für Akademie-Lektionen.
/// 'X' = Technik-Felder, 'o' = Streich-Kandidaten, '.' = leer.
struct LessonDiagram: View {
    let rows: [String]
    var body: some View {
        VStack(spacing: 1) {
            ForEach(rows.indices, id: \.self) { r in
                HStack(spacing: 1) {
                    ForEach(Array(rows[r]).indices, id: \.self) { c in
                        let symbol = Array(rows[r])[c]
                        ZStack {
                            Rectangle()
                                .fill(symbol == "X" ? Color.orange.opacity(0.45)
                                      : (symbol == "o" ? Color.red.opacity(0.20)
                                         : Color.gray.opacity(0.10)))
                            if symbol == "X" {
                                Text("✕").font(.caption.bold())
                            } else if symbol == "o" {
                                Text("○").font(.caption).foregroundStyle(.red)
                            }
                        }
                        .frame(width: 30, height: 30)
                        .overlay(Rectangle().stroke(Color.gray.opacity(0.35), lineWidth: 0.5))
                    }
                }
            }
        }
        .accessibilityLabel("Diagramm zur Technik")
    }
}

struct ChangelogView: View {
    private let entries: [(String, String)] = [
        ("Neu: Lumvero Sudoku 6.1", "Frische Startseite mit Fortschritt, Level und Schnellzugriff auf alle Modi."),
        ("Schöneres Spielbrett", "Neuer Ziffernblock mit großen, gut treffbaren Tasten, runde Werkzeug-Symbole und klare Anzeige für Zeit und Fehler."),
        ("Layout-Studio", "Vier Spiel-Layouts in den Einstellungen: Modern Flagship, Ultra-Minimalist Zen, Pro-Speedrunner Cockpit und Classic Newspaper mit Serifenschrift und Bleistift-Look."),
        ("Ziffernblock nach Wahl", "1 Reihe, 2 Reihen kompakt oder 3×3 klassisch – wird gespeichert."),
        ("Smart-Assist-Stufen", "Purist, Ausgewogen oder Komfort-Flow steuern Notiz-Bereinigung, Auto-Fehler-Löschen nach 1 Sekunde, Auto-Fokus und Ziffern-Lock."),
        ("Coach 2.0", "Neue Akademie-Lektionen (Triples, Y-Wing, XY-Chain) mit Diagrammen. Der Hinweis-Coach erkennt jetzt auch Naked/Hidden Triple, Pointing, Box/Line, X-Wing, Y-Wing und Swordfish."),
        ("Punkte-Shop & Schatztruhe", "Punkte für Hinweis-Gutscheine, Fehler-Schutzschilde, XP-Boost und das Aurora-Design ausgeben. Jeden Tag wartet eine Schatztruhe."),
        ("2-Spieler Pass-&-Play", "Abwechselnd Züge machen: Richtig +10, falsch −5 Punkte."),
        ("Sonntags-Boss & Triple-Clear", "Sonntags wird die Daily Challenge zum Boss mit +200 Bonus. Zeile, Spalte und Block in einem Zug = Triple-Clear-Bonus."),
        ("Cross-Platform-Backup", "Fortschritt als JSON exportieren und importieren – kompatibel mit der Android-Version (Format v6)."),
        ("Mega-Zoom", "Beim 16×16-Brett mit zwei Fingern zoomen, Doppeltipp setzt zurück."),
    ]
    var body: some View {
        List(entries, id: \.0) { entry in
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.0).font(.headline)
                Text(entry.1).font(.subheadline).foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
        }
        .navigationTitle("Neu in 6.1")
    }
}

struct BackupView: View {
    @EnvironmentObject var game: GameViewModel
    @State private var importText = ""
    @State private var message: String? = nil
    @State private var showFileImporter = false

    var body: some View {
        Form {
            Section("Export (Format v6, Android-kompatibel)") {
                ShareLink(item: game.exportBackup()) {
                    Label("Backup teilen / speichern", systemImage: "square.and.arrow.up")
                }
                Text(game.exportBackup())
                    .font(.caption2.monospaced())
                    .textSelection(.enabled)
                    .lineLimit(8)
            }
            Section("Import") {
                TextEditor(text: $importText)
                    .frame(minHeight: 110)
                    .font(.caption.monospaced())
                    .autocorrectionDisabled()
                Button("Aus Text importieren") {
                    message = game.importBackup(importText)
                }
                .disabled(importText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Button("Aus Datei importieren") { showFileImporter = true }
                if let message {
                    Text(message).font(.footnote).foregroundStyle(.secondary)
                }
            }
            Section {
                Text("Das Backup enthält Punkte, XP, Statistik, Erfolge, Einstellungen und das laufende Spiel. Es funktioniert auch mit der Android-Version von Lumvero Sudoku 6.x.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Backup")
        .fileImporter(isPresented: $showFileImporter,
                      allowedContentTypes: [.json, .plainText]) { result in
            switch result {
            case .success(let url):
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                if let text = try? String(contentsOf: url, encoding: .utf8) {
                    message = game.importBackup(text)
                } else {
                    message = "Datei konnte nicht gelesen werden."
                }
            case .failure:
                message = "Datei-Auswahl abgebrochen."
            }
        }
    }
}
