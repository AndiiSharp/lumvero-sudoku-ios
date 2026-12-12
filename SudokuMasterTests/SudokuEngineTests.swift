import XCTest
#if canImport(SudokuEngine)
// Swift Package (Linux/macOS ohne Xcode): Engine ist ein eigenes Modul.
@testable import SudokuEngine
#else
// Xcode-Projekt: Engine liegt im App-Target SudokuMaster.
@testable import SudokuMaster
#endif

final class SudokuEngineTests: XCTestCase {

    private func assertPuzzleValid(_ puzzle: Puzzle, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(SudokuEngine.isValidSolution(puzzle.solution, variant: puzzle.variant, size: puzzle.size,
                                                   regions: puzzle.regions, cages: puzzle.cages, marks: puzzle.marks),
                      "Lösung ungültig bei \(puzzle.variant)", file: file, line: line)
        for i in puzzle.givens.indices where puzzle.givens[i] != 0 {
            XCTAssertEqual(puzzle.givens[i], puzzle.solution[i], "Vorgabe widerspricht Lösung", file: file, line: line)
        }
        let result = SudokuEngine.solve(board: puzzle.givens, variant: puzzle.variant, size: puzzle.size,
                                        regions: puzzle.regions, cages: puzzle.cages, marks: puzzle.marks, limit: 2)
        XCTAssertEqual(result.count, 1, "Nicht eindeutig bei \(puzzle.variant) \(puzzle.difficulty)", file: file, line: line)
        XCTAssertEqual(result.solution, puzzle.solution, file: file, line: line)
    }

    func testClassicAllDifficulties() {
        for difficulty in Difficulty.allCases {
            let puzzle = SudokuEngine.generate(variant: .classic, difficulty: difficulty, seed: 42)
            assertPuzzleValid(puzzle)
        }
    }

    func testVariantsEasy() {
        for variant in SudokuVariant.allCases where variant != .mega16 {
            let puzzle = SudokuEngine.generate(variant: variant, difficulty: .easy, seed: 7)
            assertPuzzleValid(puzzle)
        }
    }

    func testMega16Easy() {
        let puzzle = SudokuEngine.generate(variant: .mega16, difficulty: .beginner, seed: 3)
        XCTAssertEqual(puzzle.size, 16)
        assertPuzzleValid(puzzle)
    }

    func testDeterministicSeed() {
        let a = SudokuEngine.generate(variant: .classic, difficulty: .medium, seed: 1234)
        let b = SudokuEngine.generate(variant: .classic, difficulty: .medium, seed: 1234)
        XCTAssertEqual(a.givens, b.givens)
        XCTAssertEqual(a.solution, b.solution)
    }

    func testSolverRejectsContradiction() {
        var board = [Int](repeating: 0, count: 81)
        board[0] = 5; board[1] = 5
        let result = SudokuEngine.solve(board: board, variant: .classic, size: 9,
                                        regions: SudokuEngine.defaultRegions(size: 9), limit: 2)
        XCTAssertEqual(result.count, 0)
    }

    func testHintNeverEliminatesSolution() {
        for variant in [SudokuVariant.classic, .sudokuX, .hyper, .jigsaw] {
            let puzzle = SudokuEngine.generate(variant: variant, difficulty: .hard, seed: 99)
            var board = puzzle.givens
            for _ in 0..<40 {
                guard let hint = SudokuEngine.hint(board: board, puzzle: puzzle) else { break }
                for elimination in hint.eliminations {
                    XCTAssertNotEqual(elimination.digit, puzzle.solution[elimination.cell],
                                      "Hinweis streicht die Lösungszahl")
                }
                if hint.digit != 0 {
                    XCTAssertEqual(hint.digit, puzzle.solution[hint.cell])
                    board[hint.cell] = hint.digit
                } else {
                    // Eliminations-Hinweis: ein Feld aus der Lösung füllen, um voranzukommen
                    if let empty = board.firstIndex(of: 0) { board[empty] = puzzle.solution[empty] }
                }
                if board == puzzle.solution { break }
            }
        }
    }

    func testCageCombinations() {
        let combos = SudokuEngine.cageCombinations(cage: Cage(cells: [0, 1], sum: 17))
        XCTAssertEqual(combos, [[8, 9]])
        let combos3 = SudokuEngine.cageCombinations(cage: Cage(cells: [0, 1, 2], sum: 6))
        XCTAssertEqual(combos3, [[1, 2, 3]])
    }

    func testLabels() {
        XCTAssertEqual(SudokuEngine.label(9, size: 16), "9")
        XCTAssertEqual(SudokuEngine.label(10, size: 16), "A")
        XCTAssertEqual(SudokuEngine.label(16, size: 16), "G")
    }
}

// MARK: - v6.0: Backup, Layout/Assist/Shop-Logik, Coach 2.0

final class V6Tests: XCTestCase {

    // MARK: Backup-Codec

    private func sampleGame() -> BackupGame {
        BackupGame(variant: "classic", difficulty: "medium",
                   puzzle: "530070000600195000098000060800060003400803001700020006060000280000419005000080079",
                   solution: "534678912672195348198342567859761423426853791713924856961537284287419635345286179",
                   values: "534678000600195000098000060800060003400803001700020006060000280000419005000080079",
                   notes: (0..<81).map { $0 == 6 ? "12" : ($0 == 7 ? "19" : "") }.joined(separator: ","),
                   elapsedSeconds: 754, mistakes: 1, hintsUsed: 2)
    }

    func testBackupRoundtripWithGame() throws {
        let data = BackupData(exportedAt: "2026-12-12T22:00:00Z",
                              profile: BackupProfile(points: 1234, xp: 2750, level: 6),
                              statistics: ["played": 42, "won": 30],
                              achievements: ["first_win", "flawless"],
                              settings: ["themeID": "midnight", "layoutStyle": "zen"],
                              currentGame: sampleGame())
        let text = try BackupCodec.encode(data)
        XCTAssertTrue(text.contains("\"schema\" : \"sudoku-master-backup\""))
        XCTAssertTrue(text.contains("\"platform\" : \"ios\""))
        let decoded = try BackupCodec.decode(text)
        XCTAssertEqual(decoded, data)
    }

    func testBackupRoundtripWithoutGameWritesNull() throws {
        let data = BackupData(exportedAt: "2026-12-12T22:00:00Z",
                              profile: BackupProfile(points: 0, xp: 0, level: 1))
        let text = try BackupCodec.encode(data)
        XCTAssertTrue(text.contains("\"currentGame\" : null"), "currentGame muss als null stehen: \(text)")
        XCTAssertNil(try BackupCodec.decode(text).currentGame)
    }

    func testBackupImportAndroidSample() throws {
        // Hartcodiertes Android-Sample (identisch zu backup-v6-sample.json).
        let notes = (0..<81).map { i -> String in
            switch i { case 6: return "12"; case 7: return "19"; case 8: return "2"; case 10: return "47"; default: return "" }
        }.joined(separator: ",")
        let json = """
        {"schema":"sudoku-master-backup","schemaVersion":6,"appVersion":"6.0","platform":"android",
         "exportedAt":"2026-12-12T22:00:00Z",
         "profile":{"points":1234,"xp":2750,"level":6},
         "statistics":{"played":42,"won":30,"currentStreak":5,"longestStreak":9,"dailyDone":7,"campaignDone":12},
         "achievements":["first_win","flawless","wins_10"],
         "settings":{"themeID":"midnight","layoutStyle":"modern","numberPadLayout":"twoRows","assistLevel":"balanced","soundOn":"true","playerName":"Andrej"},
         "currentGame":{"variant":"classic","difficulty":"medium",
           "puzzle":"530070000600195000098000060800060003400803001700020006060000280000419005000080079",
           "solution":"534678912672195348198342567859761423426853791713924856961537284287419635345286179",
           "values":"534678000600195000098000060800060003400803001700020006060000280000419005000080079",
           "notes":"\(notes)","elapsedSeconds":754,"mistakes":1,"hintsUsed":2}}
        """
        let data = try BackupCodec.decode(json)
        XCTAssertEqual(data.platform, "android")
        XCTAssertEqual(data.profile.points, 1234)
        XCTAssertEqual(data.statistics["won"], 30)
        XCTAssertEqual(data.currentGame?.variant, "classic")
        XCTAssertEqual(data.currentGame?.elapsedSeconds, 754)
        let parsedNotes = try BackupCodec.parseNotes(data.currentGame!.notes, cellCount: 81, size: 9)
        XCTAssertEqual(parsedNotes[6], [1, 2])
        XCTAssertEqual(parsedNotes[10], [4, 7])
    }

    func testBackupRejectsInvalid() {
        XCTAssertThrowsError(try BackupCodec.decode("kein json")) { XCTAssertEqual($0 as? BackupError, .invalidJSON) }
        XCTAssertThrowsError(try BackupCodec.decode(
            #"{"schema":"falsch","schemaVersion":6,"appVersion":"6.0","platform":"ios","exportedAt":"x","profile":{"points":0,"xp":0,"level":1},"statistics":{},"achievements":[],"settings":{},"currentGame":null}"#)) {
            XCTAssertEqual($0 as? BackupError, .wrongSchema("falsch"))
        }
        XCTAssertThrowsError(try BackupCodec.decode(
            #"{"schema":"sudoku-master-backup","schemaVersion":99,"appVersion":"9.0","platform":"ios","exportedAt":"x","profile":{"points":0,"xp":0,"level":1},"statistics":{},"achievements":[],"settings":{},"currentGame":null}"#)) {
            XCTAssertEqual($0 as? BackupError, .unsupportedSchemaVersion(99))
        }
        var bad = sampleGame(); bad.solution = String(repeating: "1", count: 81)
        XCTAssertThrowsError(try BackupCodec.validate(game: bad))
        var badVariant = sampleGame(); badVariant.variant = "gibtsnicht"
        XCTAssertThrowsError(try BackupCodec.validate(game: badVariant)) {
            XCTAssertEqual($0 as? BackupError, .unknownVariant("gibtsnicht"))
        }
    }

    func testBoardAndNotesCodecMega() throws {
        let board = [0, 1, 9, 10, 16, 7]
        XCTAssertEqual(BackupCodec.boardString(board), "019AG7")
        XCTAssertEqual(try BackupCodec.parseBoard("019AG7"), board)
        XCTAssertEqual(try BackupCodec.parseBoard("019ag7"), board)
        XCTAssertEqual(try BackupCodec.parseBoard("1.3"), [1, 0, 3])
        let notes: [[Int]] = [[1, 3], [], [10, 16], [5]]
        XCTAssertEqual(BackupCodec.notesString(notes), "13,,AG,5")
        XCTAssertEqual(try BackupCodec.parseNotes("13,,AG,5", cellCount: 4, size: 16), notes)
        XCTAssertEqual(try BackupCodec.parseNotes("", cellCount: 3, size: 9), [[], [], []])
        XCTAssertThrowsError(try BackupCodec.parseNotes("1,2", cellCount: 3, size: 9))
        XCTAssertThrowsError(try BackupCodec.parseBoard("12X"))
    }

    func testDifficultyIDs() {
        for difficulty in Difficulty.allCases {
            XCTAssertEqual(BackupCodec.difficulty(fromID: BackupCodec.difficultyID(difficulty)), difficulty)
            XCTAssertEqual(BackupCodec.difficulty(fromID: String(difficulty.rawValue)), difficulty)
        }
        XCTAssertNil(BackupCodec.difficulty(fromID: "unmöglich"))
    }

    // MARK: Layout / Ziffernblock / Assist

    func testLayoutAndPadOptions() {
        XCTAssertEqual(LayoutStyle.allCases.count, 4)
        XCTAssertEqual(NumberPadLayout.oneRow.columns(size: 9), 9)
        XCTAssertEqual(NumberPadLayout.oneRow.columns(size: 16), 8)
        XCTAssertEqual(NumberPadLayout.twoRows.columns(size: 9), 5)
        XCTAssertEqual(NumberPadLayout.twoRows.columns(size: 6), 3)
        XCTAssertEqual(NumberPadLayout.grid.columns(size: 9), 3)
        XCTAssertEqual(NumberPadLayout.grid.columns(size: 16), 4)
    }

    func testAssistMatrix() {
        XCTAssertFalse(AssistLevel.purist.autoNoteCleanup)
        XCTAssertFalse(AssistLevel.purist.autoErrorClear)
        XCTAssertFalse(AssistLevel.purist.digitLockAllowed)
        XCTAssertFalse(AssistLevel.purist.autoFocus(userToggle: true))
        XCTAssertTrue(AssistLevel.balanced.autoNoteCleanup)
        XCTAssertFalse(AssistLevel.balanced.autoErrorClear)
        XCTAssertTrue(AssistLevel.balanced.digitLockAllowed)
        XCTAssertTrue(AssistLevel.balanced.autoFocus(userToggle: true))
        XCTAssertFalse(AssistLevel.balanced.autoFocus(userToggle: false))
        XCTAssertTrue(AssistLevel.comfort.autoNoteCleanup)
        XCTAssertTrue(AssistLevel.comfort.autoErrorClear)
        XCTAssertTrue(AssistLevel.comfort.digitLockAllowed)
        XCTAssertTrue(AssistLevel.comfort.autoFocus(userToggle: false))
    }

    // MARK: Shop / Truhe / Boss / Wertung

    func testShopPurchaseLogic() {
        XCTAssertEqual(Shop.purchase(itemID: "hint_vouchers", points: 500, ownedOneTimeItems: []),
                       .success(newPoints: 300))
        XCTAssertEqual(Shop.purchase(itemID: "hint_vouchers", points: 199, ownedOneTimeItems: []),
                       .notEnoughPoints)
        XCTAssertEqual(Shop.purchase(itemID: "theme_aurora", points: 5000, ownedOneTimeItems: ["theme_aurora"]),
                       .alreadyOwned)
        XCTAssertEqual(Shop.purchase(itemID: "gibtsnicht", points: 5000, ownedOneTimeItems: []),
                       .unknownItem)
        // Verbrauchsgüter sind mehrfach kaufbar, Preise positiv.
        for item in Shop.items { XCTAssertGreaterThan(item.price, 0) }
    }

    func testTreasureChestDeterministicAndBounded() {
        for day in 1...28 {
            let key = String(format: "2026-12-%02d", day)
            let reward = TreasureChest.reward(dayKey: key)
            XCTAssertEqual(reward.points, TreasureChest.reward(dayKey: key).points)
            XCTAssertTrue((50...200).contains(reward.points))
            XCTAssertEqual(reward.points % 10, 0)
            XCTAssertTrue(reward.hintVouchers == 0 || reward.hintVouchers == 1)
        }
        XCTAssertTrue(TreasureChest.canClaim(lastClaimDay: "2026-12-11", today: "2026-12-12"))
        XCTAssertFalse(TreasureChest.canClaim(lastClaimDay: "2026-12-12", today: "2026-12-12"))
    }

    func testSundayBoss() {
        XCTAssertTrue(SundayBoss.isBossDay(weekday: 1))
        for weekday in 2...7 { XCTAssertFalse(SundayBoss.isBossDay(weekday: weekday)) }
        for week in 1...53 {
            let variant = SundayBoss.variant(weekOfYear: week)
            XCTAssertNotEqual(variant, .mini6)
            XCTAssertNotEqual(variant, .mega16)
        }
    }

    func testTripleClearAndWinPoints() {
        let solution = try! BackupCodec.parseBoard(
            "534678912672195348198342567859761423426853791713924856961537284287419635345286179")
        let regions = SudokuEngine.defaultRegions(size: 9)
        var board = solution; board[0] = 0
        board[0] = solution[0]
        XCTAssertEqual(FlowScoring.completedUnitCount(board: board, solution: solution,
                                                      size: 9, regions: regions, cell: 0), 3)
        var rowOnly = [Int](repeating: 0, count: 81)
        for col in 0..<9 { rowOnly[col] = solution[col] }
        XCTAssertEqual(FlowScoring.completedUnitCount(board: rowOnly, solution: solution,
                                                      size: 9, regions: regions, cell: 0), 1)
        XCTAssertEqual(FlowScoring.clearBonus(completedUnits: 3), FlowScoring.tripleClearBonus)
        XCTAssertEqual(FlowScoring.clearBonus(completedUnits: 2), FlowScoring.doubleClearBonus)
        XCTAssertEqual(FlowScoring.clearBonus(completedUnits: 1), 0)
        XCTAssertEqual(FlowScoring.winPoints(flowMultiplier: 1, mistakes: 0, bonus: 0), 160)
        XCTAssertEqual(FlowScoring.winPoints(flowMultiplier: 3, mistakes: 2, bonus: 150), 280)
    }

    func testTwoPlayerScoring() {
        XCTAssertEqual(TwoPlayerScoring.winner(scores: [30, 25]), 0)
        XCTAssertEqual(TwoPlayerScoring.winner(scores: [25, 30]), 1)
        XCTAssertNil(TwoPlayerScoring.winner(scores: [30, 30]))
        XCTAssertEqual(TwoPlayerScoring.nextPlayer(0), 1)
        XCTAssertEqual(TwoPlayerScoring.nextPlayer(1), 0)
    }

    // MARK: Coach 2.0 – synthetische Technik-Tests

    private func emptyCand() -> [[Int]] { Array(repeating: [], count: 81) }
    private func emptyBoard() -> [Int] { [Int](repeating: 0, count: 81) }

    func testNakedTripleHint() {
        var cand = emptyCand()
        cand[0] = [1, 2]; cand[1] = [2, 3]; cand[2] = [1, 3]; cand[3] = [1, 4, 5]
        let units = SudokuEngine.units(variant: .classic, size: 9, regions: SudokuEngine.defaultRegions(size: 9))
        let hint = SudokuEngine.nakedTripleHint(board: emptyBoard(), cand: cand, units: units, size: 9)
        XCTAssertEqual(hint?.title, "Naked Triple")
        XCTAssertTrue(hint?.eliminations.contains(where: { $0.cell == 3 && $0.digit == 1 }) ?? false)
    }

    func testHiddenTripleHint() {
        var cand = emptyCand()
        cand[0] = [1, 2, 9]; cand[1] = [2, 3, 9]; cand[2] = [1, 3, 9]
        for cell in 3..<9 { cand[cell] = [4, 5] }
        let units = SudokuEngine.units(variant: .classic, size: 9, regions: SudokuEngine.defaultRegions(size: 9))
        let hint = SudokuEngine.hiddenTripleHint(board: emptyBoard(), cand: cand, units: units, size: 9)
        XCTAssertEqual(hint?.title, "Hidden Triple")
        XCTAssertEqual(hint?.eliminations.count, 3)
        XCTAssertTrue(hint?.eliminations.allSatisfy { $0.digit == 9 } ?? false)
    }

    func testPointingAndBoxLineHints() {
        let regions = SudokuEngine.defaultRegions(size: 9)
        var cand = emptyCand()
        cand[0] = [5, 6]; cand[1] = [5, 6]; cand[5] = [5, 7]
        let pointing = SudokuEngine.pointingHint(board: emptyBoard(), cand: cand, size: 9, regions: regions)
        XCTAssertEqual(pointing?.title, "Pointing Pair")
        XCTAssertTrue(pointing?.eliminations.contains(where: { $0.cell == 5 && $0.digit == 5 }) ?? false)

        var cand2 = emptyCand()
        cand2[0] = [5, 6]; cand2[1] = [5, 6]; cand2[11] = [5, 7]  // Zeile 2, Spalte 3 (gleicher Block)
        let boxLine = SudokuEngine.boxLineHint(board: emptyBoard(), cand: cand2, size: 9, regions: regions)
        XCTAssertEqual(boxLine?.title, "Box/Line-Reduktion")
        XCTAssertTrue(boxLine?.eliminations.contains(where: { $0.cell == 11 && $0.digit == 5 }) ?? false)
    }

    func testXWingHint() {
        var cand = emptyCand()
        // 5 in Zeile 1+2 nur in Spalten 3+6; Ziele Zeile 4/Spalte 3 und Zeile 5/Spalte 6.
        for cell in [2, 5, 11, 14] { cand[cell] = [5, 8] }
        cand[29] = [5, 6]   // Zeile 4, Spalte 3
        cand[41] = [5, 9]   // Zeile 5, Spalte 6
        let hint = SudokuEngine.xWingHint(board: emptyBoard(), cand: cand, size: 9)
        XCTAssertEqual(hint?.title, "X-Wing")
        XCTAssertTrue(hint?.eliminations.contains(where: { $0.cell == 29 && $0.digit == 5 }) ?? false)
        XCTAssertTrue(hint?.eliminations.contains(where: { $0.cell == 41 && $0.digit == 5 }) ?? false)
    }

    func testSwordfishHint() {
        var cand = emptyCand()
        // 7 in Zeilen 1-3 nur in Spalten 1-3; Ziele Zeile 6/Spalte 1, Zeile 7/Spalte 3.
        for cell in [0, 1, 10, 11, 18, 20] { cand[cell] = [7, 8] }
        cand[45] = [7, 9]
        cand[56] = [7, 9]
        let hint = SudokuEngine.swordfishHint(board: emptyBoard(), cand: cand, size: 9)
        XCTAssertEqual(hint?.title, "Swordfish")
        XCTAssertTrue(hint?.eliminations.contains(where: { $0.cell == 45 && $0.digit == 7 }) ?? false)
        XCTAssertTrue(hint?.eliminations.contains(where: { $0.cell == 56 && $0.digit == 7 }) ?? false)
    }

    func testYWingHint() {
        var cand = emptyCand()
        cand[0] = [1, 2]    // Drehpunkt Zeile 1, Spalte 1
        cand[1] = [1, 3]    // Flügel A
        cand[9] = [2, 3]    // Flügel B
        cand[10] = [3, 4]   // sieht beide Flügel -> 3 streichen
        let ctx = SudokuEngine.context(variant: .classic, size: 9,
                                       regions: SudokuEngine.defaultRegions(size: 9), cages: [], marks: [])
        let hint = SudokuEngine.yWingHint(board: emptyBoard(), cand: cand, peers: ctx.peers, size: 9)
        XCTAssertEqual(hint?.title, "Y-Wing")
        XCTAssertTrue(hint?.eliminations.contains(where: { $0.cell == 10 && $0.digit == 3 }) ?? false)
    }

    /// Sicherheits-Sweep: Über viele Brettzustände generierter Rätsel darf
    /// keine Eliminierung den Lösungskandidaten entfernen und jeder
    /// Zahlen-Hinweis muss die Lösungszahl nennen.
    func testHintSafetySweepGeneratedPuzzles() {
        var titles: [String: Int] = [:]
        var checks = 0
        for variant in [SudokuVariant.classic, .sudokuX, .hyper, .jigsaw, .antiKnight, .killer] {
            for seed: UInt64 in [11, 23] {
                let puzzle = SudokuEngine.generate(variant: variant, difficulty: .hard, seed: seed)
                var board = puzzle.givens
                var rng = SeededRNG(seed: seed &* 31 &+ 7)
                let empties = board.indices.filter { board[$0] == 0 }.shuffled(using: &rng)
                for cell in empties {
                    if let hint = SudokuEngine.hint(board: board, puzzle: puzzle) {
                        titles[hint.title, default: 0] += 1
                        checks += 1
                        for elimination in hint.eliminations {
                            XCTAssertNotEqual(elimination.digit, puzzle.solution[elimination.cell],
                                              "\(hint.title) streicht Lösung bei \(variant) Seed \(seed)")
                        }
                        if hint.digit != 0 {
                            XCTAssertEqual(hint.digit, puzzle.solution[hint.cell],
                                           "\(hint.title) nennt falsche Zahl bei \(variant)")
                        }
                    }
                    board[cell] = puzzle.solution[cell]
                }
            }
        }
        print("Hint-Sicherheits-Sweep: \(checks) Hinweise geprüft, Techniken: \(titles)")
        XCTAssertGreaterThan(checks, 200)
    }
    /// Zweiter Sweep: stark ausgedünnte Bretter (Lösung bekannt) erzeugen
    /// reiche Kandidaten-Zustände, in denen fortgeschrittene Techniken greifen.
    /// Jede Eliminierung wird gegen die bekannte Lösung geprüft.
    func testHintSafetySweepThinnedBoards() {
        var titles: [String: Int] = [:]
        var checks = 0
        for variant in [SudokuVariant.classic, .sudokuX, .hyper, .jigsaw] {
            for seed: UInt64 in [101, 202, 303, 404, 505, 606, 707, 808] {
                let puzzle = SudokuEngine.generate(variant: variant, difficulty: .expert, seed: seed)
                var rng = SeededRNG(seed: seed &* 97 &+ 13)
                for blankCount in [45, 55, 62] {
                    var board = puzzle.solution
                    for cell in Array(0..<81).shuffled(using: &rng).prefix(blankCount) {
                        board[cell] = 0
                    }
                    guard let hint = SudokuEngine.hint(board: board, puzzle: puzzle) else { continue }
                    titles[hint.title, default: 0] += 1
                    checks += 1
                    for elimination in hint.eliminations {
                        XCTAssertNotEqual(elimination.digit, puzzle.solution[elimination.cell],
                                          "\(hint.title) streicht Lösung bei \(variant) Seed \(seed)")
                    }
                    if hint.digit != 0 {
                        XCTAssertEqual(hint.digit, puzzle.solution[hint.cell],
                                       "\(hint.title) nennt falsche Zahl bei \(variant)")
                    }
                }
            }
        }
        print("Hint-Sweep ausgedünnt: \(checks) Hinweise, Techniken: \(titles)")
        XCTAssertGreaterThan(checks, 50)
        let advanced = titles.filter { !["Naked Single", "Hidden Single", "Letzter Ausweg"].contains($0.key) }
        XCTAssertFalse(advanced.isEmpty, "Keine fortgeschrittene Technik im Sweep gesehen: \(titles)")
    }
}
