import Foundation
import SwiftUI

struct SavedGame: Codable {
    var puzzle: Puzzle
    var board: [Int]
    var notes: [[Int]]
    var mode: GameMode
    var seconds: Int
    var mistakes: Int
    var hintsUsed: Int
    var campaignLevel: Int?
    // v6.0 (optional, damit alte Spielstände weiter laden)
    var twoPlayer: Bool?
    var currentPlayer: Int?
    var playerScores: [Int]?
    var isBossGame: Bool?
    var bonusPoints: Int?
}

@MainActor
final class GameViewModel: ObservableObject {
    @Published var puzzle: Puzzle?
    @Published var board: [Int] = []
    @Published var notes: [Set<Int>] = []
    @Published var selected: Int? = nil
    @Published var mode: GameMode = .classic
    @Published var mistakes = 0
    @Published var hintsUsed = 0
    @Published var seconds = 0
    @Published var paused = false
    @Published var finished = false
    @Published var gameOver = false
    @Published var notesMode = false
    @Published var lockedDigit: Int? = nil
    @Published var flowCombo = 0
    @Published var flowMultiplier = 1
    @Published var lastHint: Hint? = nil
    @Published var toast: String? = nil
    @Published var isGenerating = false
    @Published var stats = Stats()
    @Published var campaignLevel: Int? = nil

    // v6.0: Spiel-Zusatzstatus
    @Published var twoPlayer = false
    @Published var currentPlayer = 0
    @Published var playerScores = [0, 0]
    @Published var isBossGame = false
    @Published var bonusPoints = 0          // gesammelte Double-/Triple-Clear-Boni dieses Spiels
    @Published var lastWinPoints = 0        // exakt die beim Sieg gutgeschriebenen Punkte
    private var hadTripleClear = false
    private var applyingHint = false

    // v6.0: Shop / Schatztruhe (persistiert)
    @Published var ownedOneTimeItems: [String] = [] {
        didSet { defaults.set(ownedOneTimeItems, forKey: "ownedOneTimeItems") }
    }
    @Published var hintVouchers = 0 { didSet { defaults.set(hintVouchers, forKey: "hintVouchers") } }
    @Published var mistakeShields = 0 { didSet { defaults.set(mistakeShields, forKey: "mistakeShields") } }
    @Published var lastTreasureDay = "" { didSet { defaults.set(lastTreasureDay, forKey: "lastTreasureDay") } }

    // Einstellungen (persistiert in UserDefaults)
    @Published var themeID = "midnight" { didSet { defaults.set(themeID, forKey: "themeID") } }
    @Published var soundOn = true { didSet { defaults.set(soundOn, forKey: "soundOn") } }
    @Published var musicOn = false { didSet { defaults.set(musicOn, forKey: "musicOn") } }
    @Published var hapticsOn = true { didSet { defaults.set(hapticsOn, forKey: "hapticsOn") } }
    @Published var autoFocus = false { didSet { defaults.set(autoFocus, forKey: "autoFocus") } }
    @Published var errorLimitOn = true { didSet { defaults.set(errorLimitOn, forKey: "errorLimitOn") } }
    @Published var playerName = "Spieler 1" { didSet { defaults.set(playerName, forKey: "playerName") } }
    // v6.0: Layout-Studio, Ziffernblock, Smart-Assist
    @Published var layoutStyle: LayoutStyle = .modern {
        didSet { defaults.set(layoutStyle.rawValue, forKey: "layoutStyle") }
    }
    @Published var numberPadLayout: NumberPadLayout = .oneRow {
        didSet { defaults.set(numberPadLayout.rawValue, forKey: "numberPadLayout") }
    }
    @Published var assistLevel: AssistLevel = .balanced {
        didSet {
            defaults.set(assistLevel.rawValue, forKey: "assistLevel")
            if !assistLevel.digitLockAllowed { lockedDigit = nil }
        }
    }

    private var undoStack: [([Int], [Set<Int>])] = []
    private var redoStack: [([Int], [Set<Int>])] = []
    private var lastMoveDate: Date? = nil
    private var usedNotes = false
    private let defaults = UserDefaults.standard

    var theme: ThemePalette { Themes.by(id: themeID) }
    var size: Int { puzzle?.size ?? 9 }
    var progress: Double {
        guard let puzzle else { return 0 }
        let empty = puzzle.givens.filter { $0 == 0 }.count
        guard empty > 0 else { return 1 }
        let filled = zip(board, puzzle.givens).filter { $0.0 != 0 && $0.1 == 0 }.count
        return Double(filled) / Double(empty)
    }
    var mistakeLimit: Int? {
        switch mode {
        case .hardcore: return 1
        case .zen: return nil
        default: return errorLimitOn ? 3 : nil
        }
    }
    var treasureAvailable: Bool {
        TreasureChest.canClaim(lastClaimDay: lastTreasureDay, today: Self.dayKey(Date()))
    }
    var isSundayToday: Bool {
        SundayBoss.isBossDay(weekday: Calendar.current.component(.weekday, from: Date()))
    }

    init() {
        themeID = defaults.string(forKey: "themeID") ?? "midnight"
        soundOn = defaults.object(forKey: "soundOn") as? Bool ?? true
        musicOn = defaults.bool(forKey: "musicOn")
        hapticsOn = defaults.object(forKey: "hapticsOn") as? Bool ?? true
        autoFocus = defaults.bool(forKey: "autoFocus")
        errorLimitOn = defaults.object(forKey: "errorLimitOn") as? Bool ?? true
        playerName = defaults.string(forKey: "playerName") ?? "Spieler 1"
        layoutStyle = LayoutStyle(rawValue: defaults.string(forKey: "layoutStyle") ?? "") ?? .modern
        numberPadLayout = NumberPadLayout(rawValue: defaults.string(forKey: "numberPadLayout") ?? "") ?? .oneRow
        assistLevel = AssistLevel(rawValue: defaults.string(forKey: "assistLevel") ?? "") ?? .balanced
        ownedOneTimeItems = defaults.stringArray(forKey: "ownedOneTimeItems") ?? []
        hintVouchers = defaults.integer(forKey: "hintVouchers")
        mistakeShields = defaults.integer(forKey: "mistakeShields")
        lastTreasureDay = defaults.string(forKey: "lastTreasureDay") ?? ""
        AudioManager.shared.soundEnabled = soundOn
        AudioManager.shared.musicEnabled = musicOn
        loadStats(); loadSavedGame()
    }

    // MARK: Spiel starten

    func newGame(variant: SudokuVariant, difficulty: Difficulty, mode: GameMode,
                 seed: UInt64? = nil, campaignLevel: Int? = nil,
                 twoPlayer: Bool = false, isBoss: Bool = false) {
        isGenerating = true
        let useSeed = seed ?? UInt64(Date().timeIntervalSince1970 * 1000)
        Task.detached(priority: .userInitiated) {
            let puzzle = SudokuEngine.generate(variant: variant, difficulty: difficulty, seed: useSeed)
            await MainActor.run {
                self.start(puzzle: puzzle, mode: mode, campaignLevel: campaignLevel,
                           twoPlayer: twoPlayer, isBoss: isBoss)
                self.isGenerating = false
            }
        }
    }

    func dailyGame() {
        let now = Date()
        let day = Self.dayKey(now)
        var hash: UInt64 = 1469598103934665603
        for byte in day.utf8 { hash = (hash ^ UInt64(byte)) &* 1099511628211 }
        if isSundayToday {
            // Sonntags-Boss: rotierende Variante, Experten-Grad, Bonus-Punkte.
            let week = Calendar.current.component(.weekOfYear, from: now)
            newGame(variant: SundayBoss.variant(weekOfYear: week), difficulty: .expert,
                    mode: .daily, seed: hash, isBoss: true)
        } else {
            newGame(variant: .classic, difficulty: .medium, mode: .daily, seed: hash)
        }
    }

    func quickPlay() {
        let variant = SudokuVariant(rawValue: defaults.string(forKey: "lastVariant") ?? "classic") ?? .classic
        let difficulty = Difficulty(rawValue: defaults.integer(forKey: "lastDifficulty")) ?? .medium
        newGame(variant: variant, difficulty: difficulty, mode: .classic)
    }

    func twoPlayerGame() {
        newGame(variant: .classic, difficulty: .medium, mode: .classic, twoPlayer: true)
    }

    private func start(puzzle: Puzzle, mode: GameMode, campaignLevel: Int?,
                       twoPlayer: Bool, isBoss: Bool) {
        self.puzzle = puzzle
        board = puzzle.givens
        notes = Array(repeating: [], count: puzzle.size * puzzle.size)
        selected = nil; mistakes = 0; hintsUsed = 0; seconds = 0
        paused = false; finished = false; gameOver = false
        flowCombo = 0; flowMultiplier = 1; lastHint = nil; usedNotes = false
        undoStack = []; redoStack = []
        self.mode = mode
        self.campaignLevel = campaignLevel
        self.twoPlayer = twoPlayer
        currentPlayer = 0; playerScores = [0, 0]
        isBossGame = isBoss
        bonusPoints = 0; hadTripleClear = false
        defaults.set(puzzle.variant.rawValue, forKey: "lastVariant")
        defaults.set(puzzle.difficulty.rawValue, forKey: "lastDifficulty")
        stats.played += 1
        saveStats(); saveGame()
    }

    // MARK: Eingabe

    func tapCell(_ index: Int) {
        guard puzzle != nil, !paused, !finished, !gameOver else { return }
        if let locked = lockedDigit, assistLevel.digitLockAllowed, puzzle!.givens[index] == 0 {
            selected = index
            enter(digit: locked)
            return
        }
        selected = index
        AudioManager.shared.play("sfx_tap")
    }

    func toggleLock(digit: Int) {
        guard assistLevel.digitLockAllowed else {
            toast = "Ziffern-Lock ist auf Stufe Purist deaktiviert"
            return
        }
        lockedDigit = lockedDigit == digit ? nil : digit
    }

    func tapDigit(_ digit: Int) {
        guard let puzzle, !paused, !finished, !gameOver else { return }
        if notesMode {
            guard let cell = selected, puzzle.givens[cell] == 0, board[cell] == 0 else { return }
            pushUndo()
            if notes[cell].contains(digit) { notes[cell].remove(digit) } else { notes[cell].insert(digit) }
            usedNotes = true
            if hapticsOn { AudioManager.shared.haptic(.light) }
            saveGame()
            return
        }
        enter(digit: digit)
    }

    private func enter(digit: Int) {
        guard let puzzle, let cell = selected, puzzle.givens[cell] == 0 else { return }
        guard board[cell] != digit else { return }  // kein Bonus-Farming durch Wiederholen
        pushUndo()
        board[cell] = digit
        notes[cell] = []
        // Smart-Assist: Zahl aus Notizen der Peers entfernen (nicht bei Purist)
        if assistLevel.autoNoteCleanup {
            for peer in peerCells(of: cell, puzzle: puzzle) { notes[peer].remove(digit) }
        }
        if digit == puzzle.solution[cell] {
            AudioManager.shared.play("sfx_place")
            if hapticsOn { AudioManager.shared.haptic(.medium) }
            updateFlow()
            // Double-/Triple-Clear-Bonus (Anzeige = Gutschrift beim Sieg)
            let completed = FlowScoring.completedUnitCount(
                board: board, solution: puzzle.solution, size: puzzle.size,
                regions: puzzle.regions, cell: cell)
            let clearBonus = FlowScoring.clearBonus(completedUnits: completed)
            if clearBonus > 0 {
                bonusPoints += clearBonus
                if completed == 3 { hadTripleClear = true }
            }
            if twoPlayer && !applyingHint {
                playerScores[currentPlayer] += TwoPlayerScoring.correctPoints
                currentPlayer = TwoPlayerScoring.nextPlayer(currentPlayer)
            }
            checkWin()
            if clearBonus > 0 && !finished {
                toast = completed == 3
                    ? "Triple-Clear! +\(clearBonus) Bonus"
                    : "Double-Clear! +\(clearBonus) Bonus"
            }
            if assistLevel.autoFocus(userToggle: autoFocus) && !finished { focusNext(after: cell) }
        } else {
            flowCombo = 0; flowMultiplier = 1
            AudioManager.shared.play("sfx_error")
            if hapticsOn { AudioManager.shared.notify(.error) }
            if mistakeShields > 0 {
                mistakeShields -= 1
                toast = "Schutzschild hat den Fehler abgefangen"
            } else {
                mistakes += 1
                if let limit = mistakeLimit, mistakes >= limit { gameOver = true }
            }
            if twoPlayer && !applyingHint {
                playerScores[currentPlayer] += TwoPlayerScoring.wrongPoints
                currentPlayer = TwoPlayerScoring.nextPlayer(currentPlayer)
            }
            // Komfort-Flow: falsche Zahl nach 1 Sekunde automatisch löschen
            if assistLevel.autoErrorClear && !gameOver {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                    guard let self, let puzzle = self.puzzle,
                          cell < self.board.count,
                          self.board[cell] == digit,
                          digit != puzzle.solution[cell],
                          !self.finished else { return }
                    self.board[cell] = 0
                    self.redoStack = []
                    self.saveGame()
                }
            }
        }
        saveGame()
    }

    private func updateFlow() {
        let now = Date()
        if let last = lastMoveDate, now.timeIntervalSince(last) <= 12 {
            flowCombo += 1
        } else {
            flowCombo = 1
        }
        lastMoveDate = now
        flowMultiplier = min(10, 1 + flowCombo / 3)
    }

    private func focusNext(after cell: Int) {
        guard let puzzle else { return }
        let total = puzzle.size * puzzle.size
        for step in 1...total {
            let idx = (cell + step) % total
            if board[idx] == 0 { selected = idx; return }
        }
    }

    func erase() {
        guard let puzzle, let cell = selected, puzzle.givens[cell] == 0 else { return }
        pushUndo()
        board[cell] = 0; notes[cell] = []
        AudioManager.shared.play("sfx_erase")
        saveGame()
    }

    func autoCandidates() {
        guard let puzzle else { return }
        pushUndo()
        for i in board.indices where board[i] == 0 {
            var used = Set<Int>()
            for peer in peerCells(of: i, puzzle: puzzle) where board[peer] != 0 { used.insert(board[peer]) }
            notes[i] = Set((1...puzzle.size).filter { !used.contains($0) })
        }
        usedNotes = true
        saveGame()
    }

    func requestHint() {
        guard let puzzle else { return }
        lastHint = SudokuEngine.hint(board: board, puzzle: puzzle)
        if let hint = lastHint { selected = hint.cell }
    }

    func applyHint() {
        guard let hint = lastHint, puzzle != nil else { return }
        var usedVoucher = false
        if hintVouchers > 0 {
            hintVouchers -= 1
            usedVoucher = true
            toast = "Hinweis-Gutschein eingelöst (\(hintVouchers) übrig)"
        } else {
            hintsUsed += 1
        }
        if hint.digit != 0 {
            selected = hint.cell
            let wasNotes = notesMode; notesMode = false
            applyingHint = true
            enter(digit: hint.digit)
            applyingHint = false
            notesMode = wasNotes
        } else {
            pushUndo()
            for elimination in hint.eliminations { notes[elimination.cell].remove(elimination.digit) }
            toast = "\(hint.eliminations.count) Kandidaten gestrichen"
                + (usedVoucher ? " (Gutschein eingelöst)" : "")
            saveGame()
        }
        lastHint = nil
    }

    func peerCells(of cell: Int, puzzle: Puzzle) -> Set<Int> {
        var peers = Set<Int>()
        for unit in SudokuEngine.units(variant: puzzle.variant, size: puzzle.size, regions: puzzle.regions)
        where unit.contains(cell) {
            peers.formUnion(unit)
        }
        peers.remove(cell)
        return peers
    }

    func remainingCount(of digit: Int) -> Int {
        size - board.filter { $0 == digit }.count
    }

    // MARK: Undo/Redo

    private func pushUndo() {
        undoStack.append((board, notes))
        if undoStack.count > 500 { undoStack.removeFirst() }
        redoStack = []
    }
    func undo() {
        guard let last = undoStack.popLast() else { return }
        redoStack.append((board, notes))
        board = last.0; notes = last.1
        AudioManager.shared.play("sfx_undo")
        saveGame()
    }
    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append((board, notes))
        board = next.0; notes = next.1
        saveGame()
    }

    // MARK: Shop & Schatztruhe

    /// Kauft einen Shop-Artikel; Rückgabe ist die Nutzer-Meldung.
    /// Anzeige-Preis = abgebuchte Punkte (Shop.purchase ist die einzige Preisquelle).
    func buy(itemID: String) -> String {
        switch Shop.purchase(itemID: itemID, points: stats.points,
                             ownedOneTimeItems: Set(ownedOneTimeItems)) {
        case .unknownItem:
            return "Unbekannter Artikel."
        case .alreadyOwned:
            return "Bereits freigeschaltet."
        case .notEnoughPoints:
            let price = Shop.item(id: itemID)?.price ?? 0
            return "Nicht genug Punkte: \(price) nötig, du hast \(stats.points)."
        case .success(let newPoints):
            stats.points = newPoints
            var message = ""
            switch itemID {
            case "hint_vouchers":
                hintVouchers += 3
                message = "3 Hinweis-Gutscheine erhalten (jetzt \(hintVouchers))."
            case "mistake_shield":
                mistakeShields += 1
                message = "Fehler-Schutzschild erhalten (jetzt \(mistakeShields))."
            case "xp_boost":
                stats.xp += 250
                message = "+250 XP gutgeschrieben (Level \(stats.level))."
            case "theme_aurora":
                ownedOneTimeItems.append(itemID)
                message = "Aurora-Design freigeschaltet – im Profil auswählbar."
            default:
                message = "Gekauft."
            }
            unlockAchievement("shop_first")
            saveStats()
            return message
        }
    }

    /// Öffnet die tägliche Schatztruhe; Rückgabe ist die Nutzer-Meldung mit
    /// exakt den gutgeschriebenen Beträgen, nil wenn heute schon geöffnet.
    func claimTreasure() -> String? {
        let today = Self.dayKey(Date())
        guard TreasureChest.canClaim(lastClaimDay: lastTreasureDay, today: today) else { return nil }
        let reward = TreasureChest.reward(dayKey: today)
        stats.points += reward.points
        hintVouchers += reward.hintVouchers
        lastTreasureDay = today
        unlockAchievement("treasure_first")
        saveStats()
        AudioManager.shared.play("sfx_achievement")
        if reward.hintVouchers > 0 {
            return "Schatztruhe: +\(reward.points) Punkte und +\(reward.hintVouchers) Hinweis-Gutschein!"
        }
        return "Schatztruhe: +\(reward.points) Punkte!"
    }

    // MARK: Sieg / Statistik

    private func checkWin() {
        guard let puzzle, board == puzzle.solution else { return }
        finished = true
        AudioManager.shared.play("sfx_win")
        if hapticsOn { AudioManager.shared.notify(.success) }
        stats.won += 1
        let gained = FlowScoring.winPoints(
            flowMultiplier: flowMultiplier, mistakes: mistakes,
            bonus: bonusPoints + (isBossGame ? SundayBoss.bonusPoints : 0))
        lastWinPoints = gained
        stats.points += gained
        stats.xp += gained
        let key = "\(puzzle.variant.rawValue)-\(puzzle.difficulty.rawValue)"
        if stats.bestTimes[key] == nil || seconds < stats.bestTimes[key]! {
            stats.bestTimes[key] = seconds
        }
        stats.currentStreak += 1
        stats.longestStreak = max(stats.longestStreak, stats.currentStreak)
        if mode == .daily {
            let day = Self.dayKey(Date())
            if !stats.dailyDone.contains(day) { stats.dailyDone.append(day) }
            stats.lastDailyDay = day
        }
        if let level = campaignLevel, !stats.campaignDone.contains(level) {
            stats.campaignDone.append(level)
        }
        stats.history.insert("\(puzzle.variant.name) · \(puzzle.difficulty.name) · \(Self.timeString(seconds))", at: 0)
        stats.history = Array(stats.history.prefix(50))
        unlockAchievements(puzzle: puzzle)
        if hadTripleClear { unlockAchievement("triple_clear") }
        if isBossGame { unlockAchievement("boss_slayer") }
        if twoPlayer { unlockAchievement("duo_win") }
        saveStats()
        defaults.removeObject(forKey: "savedGame")
    }

    func unlockAchievement(_ id: String) {
        guard !stats.unlockedAchievements.contains(id) else { return }
        stats.unlockedAchievements.append(id)
        if let achievement = Content.achievements.first(where: { $0.id == id }) {
            toast = "Erfolg freigeschaltet: \(achievement.name)"
            AudioManager.shared.play("sfx_achievement")
        }
        saveStats()
    }

    private func unlockAchievements(puzzle: Puzzle) {
        func unlock(_ id: String, _ condition: Bool) {
            if condition { unlockAchievement(id) }
        }
        unlock("first_win", stats.won >= 1)
        unlock("wins_10", stats.won >= 10)
        unlock("wins_50", stats.won >= 50)
        unlock("wins_100", stats.won >= 100)
        unlock("flawless", mistakes == 0)
        unlock("no_hints", hintsUsed == 0)
        unlock("daily_7", stats.dailyDone.count >= 7)
        unlock("streak_7", stats.currentStreak >= 7)
        unlock("variant_explorer", puzzle.variant != .classic)
        unlock("grandmaster", puzzle.difficulty == .grandmaster)
        unlock("speed", seconds < 180 && seconds > 0)
        unlock("minimalist", !usedNotes)
        unlock("comeback", mistakes == 2)
        unlock("campaign_10", stats.campaignDone.count >= 10)
        let hour = Calendar.current.component(.hour, from: Date())
        unlock("night_owl", hour < 5)
        let weekday = Calendar.current.component(.weekday, from: Date())
        if weekday == 7 { defaults.set(true, forKey: "wonOnSaturday") }
        if weekday == 1 { defaults.set(true, forKey: "wonOnSunday") }
        unlock("weekend", defaults.bool(forKey: "wonOnSaturday") && defaults.bool(forKey: "wonOnSunday"))
    }

    // MARK: Cross-Platform-Backup (Format v6)

    func exportBackup() -> String {
        var statistics: [String: Int64] = [
            "played": Int64(stats.played),
            "won": Int64(stats.won),
            "currentStreak": Int64(stats.currentStreak),
            "longestStreak": Int64(stats.longestStreak),
            "dailyDone": Int64(stats.dailyDone.count),
            "campaignDone": Int64(stats.campaignDone.count),
            "hintVouchers": Int64(hintVouchers),
            "mistakeShields": Int64(mistakeShields),
        ]
        for (key, value) in stats.bestTimes { statistics["bestTime_\(key)"] = Int64(value) }
        let settings: [String: String] = [
            "themeID": themeID,
            "layoutStyle": layoutStyle.rawValue,
            "numberPadLayout": numberPadLayout.rawValue,
            "assistLevel": assistLevel.rawValue,
            "soundOn": soundOn ? "true" : "false",
            "musicOn": musicOn ? "true" : "false",
            "hapticsOn": hapticsOn ? "true" : "false",
            "autoFocus": autoFocus ? "true" : "false",
            "errorLimitOn": errorLimitOn ? "true" : "false",
            "playerName": playerName,
            // Verlustfreie Zusatzdaten für den eigenen Roundtrip (andere Plattformen
            // dürfen unbekannte Settings-Schlüssel ignorieren):
            "ownedOneTimeItems": ownedOneTimeItems.joined(separator: ","),
            "campaignDoneList": stats.campaignDone.map(String.init).joined(separator: ","),
            "dailyDoneList": stats.dailyDone.joined(separator: ","),
            "lastTreasureDay": lastTreasureDay,
        ]
        var currentGame: BackupGame? = nil
        if let puzzle, !finished {
            currentGame = BackupGame(
                variant: puzzle.variant.rawValue,
                difficulty: BackupCodec.difficultyID(puzzle.difficulty),
                puzzle: BackupCodec.boardString(puzzle.givens),
                solution: BackupCodec.boardString(puzzle.solution),
                values: BackupCodec.boardString(board),
                notes: BackupCodec.notesString(notes.map { Array($0) }),
                elapsedSeconds: Int64(seconds),
                mistakes: mistakes,
                hintsUsed: hintsUsed)
        }
        let data = BackupData(
            exportedAt: BackupCodec.iso8601UTC(Date()),
            profile: BackupProfile(points: stats.points, xp: stats.xp, level: stats.level),
            statistics: statistics,
            achievements: stats.unlockedAchievements,
            settings: settings,
            currentGame: currentGame)
        return (try? BackupCodec.encode(data)) ?? "{}"
    }

    /// Importiert ein v6-Backup (iOS oder Android). Rückgabe: Nutzer-Meldung.
    func importBackup(_ text: String) -> String {
        let data: BackupData
        do {
            data = try BackupCodec.decode(text)
        } catch let error as BackupError {
            switch error {
            case .invalidJSON: return "Import fehlgeschlagen: kein gültiges JSON."
            case .wrongSchema(let schema): return "Import fehlgeschlagen: unbekanntes Schema '\(schema)'."
            case .unsupportedSchemaVersion(let version):
                return "Import fehlgeschlagen: Backup-Version \(version) wird nicht unterstützt."
            case .invalidBoard(let reason): return "Import fehlgeschlagen: \(reason)."
            case .invalidNotes: return "Import fehlgeschlagen: Notizen passen nicht zum Brett."
            case .unknownVariant(let variant): return "Import fehlgeschlagen: unbekannte Variante '\(variant)'."
            case .unknownDifficulty(let difficulty):
                return "Import fehlgeschlagen: unbekannte Schwierigkeit '\(difficulty)'."
            }
        } catch {
            return "Import fehlgeschlagen."
        }

        // Profil & Statistik
        stats.points = data.profile.points
        stats.xp = data.profile.xp > 0 ? data.profile.xp
            : max(0, (data.profile.level - 1) * 500)
        if let value = data.statistics["played"] { stats.played = Int(value) }
        if let value = data.statistics["won"] { stats.won = Int(value) }
        if let value = data.statistics["currentStreak"] { stats.currentStreak = Int(value) }
        if let value = data.statistics["longestStreak"] { stats.longestStreak = Int(value) }
        if let value = data.statistics["hintVouchers"] { hintVouchers = Int(value) }
        if let value = data.statistics["mistakeShields"] { mistakeShields = Int(value) }
        for (key, value) in data.statistics where key.hasPrefix("bestTime_") {
            stats.bestTimes[String(key.dropFirst("bestTime_".count))] = Int(value)
        }
        // Erfolge zusammenführen (nichts geht verloren)
        for id in data.achievements where !stats.unlockedAchievements.contains(id) {
            stats.unlockedAchievements.append(id)
        }
        // Einstellungen (nur bekannte Schlüssel, Werte validiert)
        let s = data.settings
        if let value = s["ownedOneTimeItems"] {
            ownedOneTimeItems = value.split(separator: ",").map(String.init)
        }
        if let value = s["themeID"], Themes.all.contains(where: { $0.id == value }) { themeID = value }
        if let value = s["layoutStyle"], let parsed = LayoutStyle(rawValue: value) { layoutStyle = parsed }
        if let value = s["numberPadLayout"], let parsed = NumberPadLayout(rawValue: value) { numberPadLayout = parsed }
        if let value = s["assistLevel"], let parsed = AssistLevel(rawValue: value) { assistLevel = parsed }
        if let value = s["soundOn"] { soundOn = value == "true"; AudioManager.shared.soundEnabled = soundOn }
        if let value = s["musicOn"] { musicOn = value == "true"; AudioManager.shared.musicEnabled = musicOn }
        if let value = s["hapticsOn"] { hapticsOn = value == "true" }
        if let value = s["autoFocus"] { autoFocus = value == "true" }
        if let value = s["errorLimitOn"] { errorLimitOn = value == "true" }
        if let value = s["playerName"], !value.isEmpty { playerName = value }
        if let value = s["campaignDoneList"] {
            stats.campaignDone = value.split(separator: ",").compactMap { Int($0) }
        }
        if let value = s["dailyDoneList"] {
            stats.dailyDone = value.split(separator: ",").map(String.init)
        }
        if let value = s["lastTreasureDay"] { lastTreasureDay = value }

        // Laufendes Spiel
        var gameNote = "Kein laufendes Spiel im Backup."
        if let game = data.currentGame,
           let variant = SudokuVariant(rawValue: game.variant),
           let difficulty = BackupCodec.difficulty(fromID: game.difficulty),
           let givens = try? BackupCodec.parseBoard(game.puzzle),
           let solution = try? BackupCodec.parseBoard(game.solution),
           let values = try? BackupCodec.parseBoard(game.values) {
            let size = BackupCodec.boardSize(cellCount: givens.count)
            let regions = SudokuEngine.defaultRegions(size: size)
            // Varianten, deren Zusatzstruktur (Käfige/Regionen/Markierungen) das
            // Backup-Format nicht enthält, werden ehrlich als Klassisch importiert,
            // wenn die Lösung klassisch gültig ist – sonst wird das Spiel übersprungen.
            let reconstructible: [SudokuVariant] = [.classic, .sudokuX, .hyper, .antiKnight,
                                                    .antiKing, .mini6, .mega16]
            var importVariant = variant
            var importable = reconstructible.contains(variant)
            if !importable,
               SudokuEngine.isValidSolution(solution, variant: .classic, size: size, regions: regions) {
                importVariant = .classic
                importable = true
                gameNote = "Spiel importiert (Variante \(variant.name) als Klassisch, da Käfige/Regionen nicht im Backup stehen)."
            }
            if importable {
                puzzle = Puzzle(variant: importVariant, difficulty: difficulty, size: size,
                                givens: givens, solution: solution, regions: regions,
                                cages: [], marks: [], seed: 0)
                board = values
                let parsedNotes = (try? BackupCodec.parseNotes(game.notes, cellCount: givens.count, size: size))
                    ?? Array(repeating: [], count: givens.count)
                notes = parsedNotes.map { Set($0) }
                mode = .classic
                seconds = Int(game.elapsedSeconds)
                mistakes = game.mistakes
                hintsUsed = game.hintsUsed
                selected = nil; paused = false; finished = false; gameOver = false
                twoPlayer = false; isBossGame = false; bonusPoints = 0; campaignLevel = nil
                undoStack = []; redoStack = []
                if importVariant == variant {
                    gameNote = "Laufendes Spiel importiert."
                }
                saveGame()
            } else {
                gameNote = "Spiel nicht importiert: Variante \(variant.name) lässt sich aus dem Backup nicht rekonstruieren."
            }
        }
        saveStats()
        return "Backup von \(data.platform == "android" ? "Android" : "iOS") importiert. \(gameNote)"
    }

    // MARK: Persistenz

    func saveGame() {
        guard let puzzle, !finished else { return }
        let saved = SavedGame(puzzle: puzzle, board: board, notes: notes.map { Array($0) },
                              mode: mode, seconds: seconds, mistakes: mistakes,
                              hintsUsed: hintsUsed, campaignLevel: campaignLevel,
                              twoPlayer: twoPlayer, currentPlayer: currentPlayer,
                              playerScores: playerScores, isBossGame: isBossGame,
                              bonusPoints: bonusPoints)
        if let data = try? JSONEncoder().encode(saved) {
            defaults.set(data, forKey: "savedGame")
        }
    }

    private func loadSavedGame() {
        guard let data = defaults.data(forKey: "savedGame"),
              let saved = try? JSONDecoder().decode(SavedGame.self, from: data) else { return }
        puzzle = saved.puzzle; board = saved.board
        notes = saved.notes.map { Set($0) }
        mode = saved.mode; seconds = saved.seconds
        mistakes = saved.mistakes; hintsUsed = saved.hintsUsed
        campaignLevel = saved.campaignLevel
        twoPlayer = saved.twoPlayer ?? false
        currentPlayer = saved.currentPlayer ?? 0
        playerScores = saved.playerScores ?? [0, 0]
        isBossGame = saved.isBossGame ?? false
        bonusPoints = saved.bonusPoints ?? 0
    }

    private func saveStats() {
        if let data = try? JSONEncoder().encode(stats) { defaults.set(data, forKey: "stats") }
    }

    // MARK: Screenshot-Modus (nur mit Startargument -shot)

    func screenshotSetup(scene: String) {
        stats.xp = 6_350; stats.points = 4_870; stats.won = 87; stats.played = 96
        stats.currentStreak = 12; stats.longestStreak = 21
        stats.unlockedAchievements = Array(Content.achievements.prefix(9).map(\.id))
        playerName = "Spieler 1"
        layoutStyle = scene == "zen" ? .zen : .modern
        numberPadLayout = .oneRow
        switch scene {
        case "killer": themeID = "ocean"
        case "notes": themeID = "paper"
        case "zen": themeID = "nordic"
        case "home": themeID = "neon"
        default: themeID = "midnight"
        }
        let variant: SudokuVariant = scene == "killer" ? .killer : .classic
        let difficulty: Difficulty = scene == "killer" ? .hard : .medium
        let p = SudokuEngine.generate(variant: variant, difficulty: difficulty, seed: 20261212)
        puzzle = p
        board = p.givens
        notes = Array(repeating: [], count: p.size * p.size)
        let empty = (0..<p.givens.count).filter { p.givens[$0] == 0 }
        for (k, i) in empty.enumerated() where k % 5 < 2 { board[i] = p.solution[i] }
        if scene == "notes" || scene == "game" {
            var filled = 0
            for i in empty where board[i] == 0 && filled < 14 {
                let r = i / p.size, c = i % p.size
                notes[i] = Set([p.solution[i], (p.solution[i] % 9) + 1, ((r + c) % 9) + 1])
                filled += 1
            }
        }
        selected = empty.first { board[$0] == 0 }
        mode = .classic; seconds = 274; mistakes = 0; hintsUsed = 1
        paused = false; finished = false; gameOver = false
        flowMultiplier = scene == "game" ? 2 : 1
        notesMode = scene == "notes"
    }
    private func loadStats() {
        if let data = defaults.data(forKey: "stats"),
           let decoded = try? JSONDecoder().decode(Stats.self, from: data) { stats = decoded }
    }

    static func dayKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "de_DE")
        return formatter.string(from: date)
    }
    static func timeString(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}
