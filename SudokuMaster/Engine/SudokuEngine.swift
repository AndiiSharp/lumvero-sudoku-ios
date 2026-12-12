import Foundation

// Reine Sudoku-Engine (nur Foundation) – Generator, Solver, Eindeutigkeit, Hinweise.
// Wird sowohl von der SwiftUI-App als auch von den Unit-Tests (Xcode + SwiftPM/Linux) genutzt.

public struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64
    public init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

public enum SudokuVariant: String, CaseIterable, Codable, Identifiable {
    case classic, sudokuX, killer, hyper, jigsaw, antiKnight, antiKing, consecutive, greaterThan, mini6, mega16
    public var id: String { rawValue }
    public var name: String {
        switch self {
        case .classic: return "Klassisch"
        case .sudokuX: return "Sudoku X"
        case .killer: return "Killer"
        case .hyper: return "Hyper (Windoku)"
        case .jigsaw: return "Jigsaw"
        case .antiKnight: return "Anti-Springer"
        case .antiKing: return "Anti-König"
        case .consecutive: return "Aufeinanderfolgend"
        case .greaterThan: return "Größer-als"
        case .mini6: return "Mini 6×6"
        case .mega16: return "Mega 16×16"
        }
    }
    public var rule: String {
        switch self {
        case .classic: return "Jede Zahl 1–9 genau einmal pro Zeile, Spalte und Block."
        case .sudokuX: return "Zusätzlich gilt 1–9 auf beiden Diagonalen."
        case .killer: return "Zahlen in einem Käfig summieren sich zur kleinen Zahl oben links und wiederholen sich im Käfig nicht."
        case .hyper: return "Zusätzlich gilt 1–9 in den vier markierten Fenstern."
        case .jigsaw: return "Statt 3×3-Blöcken gelten die unregelmäßig geformten Regionen."
        case .antiKnight: return "Gleiche Zahlen dürfen nicht im Springer-Abstand stehen."
        case .antiKing: return "Gleiche Zahlen dürfen sich auch diagonal nicht berühren."
        case .consecutive: return "Ein Punkt zwischen zwei Feldern bedeutet: Die Zahlen folgen direkt aufeinander."
        case .greaterThan: return "Das Zeichen zwischen zwei Feldern zeigt, welche Zahl größer ist."
        case .mini6: return "Zahlen 1–6, Blöcke sind 2×3 groß."
        case .mega16: return "Zahlen 1–9 und A–G, Blöcke sind 4×4 groß."
        }
    }
    public var size: Int { self == .mini6 ? 6 : (self == .mega16 ? 16 : 9) }
}

public enum Difficulty: Int, CaseIterable, Codable, Identifiable {
    case beginner = 0, easy, medium, hard, expert, grandmaster
    public var id: Int { rawValue }
    public var name: String { ["Anfänger", "Leicht", "Mittel", "Schwer", "Experte", "Großmeister"][rawValue] }
    /// Ziel-Anteil der Vorgaben (wird beim Graben angestrebt, Eindeutigkeit hat Vorrang).
    public var givenFraction: Double { [0.52, 0.46, 0.40, 0.35, 0.30, 0.26][rawValue] }
}

public struct Cage: Codable, Equatable {
    public var cells: [Int]
    public var sum: Int
    public init(cells: [Int], sum: Int) { self.cells = cells; self.sum = sum }
}

public enum MarkKind: String, Codable { case consecutive, greater }
/// Markierung zwischen zwei benachbarten Zellen. Bei .greater gilt board[a] > board[b].
public struct Mark: Codable, Equatable {
    public var a: Int; public var b: Int; public var kind: MarkKind
    public init(a: Int, b: Int, kind: MarkKind) { self.a = a; self.b = b; self.kind = kind }
}

public struct Puzzle: Codable, Equatable {
    public var variant: SudokuVariant
    public var difficulty: Difficulty
    public var size: Int
    public var givens: [Int]
    public var solution: [Int]
    public var regions: [Int]          // Region-ID je Zelle
    public var cages: [Cage]
    public var marks: [Mark]
    public var seed: UInt64
    public init(variant: SudokuVariant, difficulty: Difficulty, size: Int, givens: [Int], solution: [Int],
                regions: [Int], cages: [Cage], marks: [Mark], seed: UInt64) {
        self.variant = variant; self.difficulty = difficulty; self.size = size
        self.givens = givens; self.solution = solution; self.regions = regions
        self.cages = cages; self.marks = marks; self.seed = seed
    }
}

public struct Hint: Equatable {
    public var title: String
    public var explanation: String
    public var cell: Int
    public var digit: Int              // 0 bei reinen Eliminations-Hinweisen
    public var eliminations: [(cell: Int, digit: Int)]
    public static func == (l: Hint, r: Hint) -> Bool {
        l.title == r.title && l.cell == r.cell && l.digit == r.digit
    }
}

public enum SudokuEngine {

    // MARK: Geometrie / Constraints

    public static func boxDims(size: Int) -> (rows: Int, cols: Int) {
        switch size { case 6: return (2, 3); case 16: return (4, 4); default: return (3, 3) }
    }

    public static func defaultRegions(size: Int) -> [Int] {
        let (br, bc) = boxDims(size: size)
        return (0..<(size * size)).map { i in
            let r = i / size, c = i % size
            return (r / br) * (size / bc) + (c / bc)
        }
    }

    /// Alle Einheiten (Zeilen, Spalten, Regionen, ggf. Diagonalen/Fenster), in denen keine Zahl doppelt stehen darf.
    public static func units(variant: SudokuVariant, size: Int, regions: [Int]) -> [[Int]] {
        var result: [[Int]] = []
        for r in 0..<size { result.append((0..<size).map { r * size + $0 }) }
        for c in 0..<size { result.append((0..<size).map { $0 * size + c }) }
        for region in Set(regions).sorted() {
            result.append((0..<(size * size)).filter { regions[$0] == region })
        }
        if variant == .sudokuX && size == 9 {
            result.append((0..<9).map { $0 * 9 + $0 })
            result.append((0..<9).map { $0 * 9 + (8 - $0) })
        }
        if variant == .hyper && size == 9 {
            for top in [1, 5] { for left in [1, 5] {
                var window: [Int] = []
                for dr in 0..<3 { for dc in 0..<3 { window.append((top + dr) * 9 + left + dc) } }
                result.append(window)
            } }
        }
        return result
    }

    /// Zusatz-Paare, die nicht gleich sein dürfen (Anti-Springer / Anti-König).
    public static func forbiddenPairs(variant: SudokuVariant, size: Int) -> [(Int, Int)] {
        guard variant == .antiKnight || variant == .antiKing else { return [] }
        let offsets: [(Int, Int)] = variant == .antiKnight
            ? [(1, 2), (2, 1), (2, -1), (1, -2)]
            : [(1, 1), (1, -1)]
        var pairs: [(Int, Int)] = []
        for r in 0..<size { for c in 0..<size {
            for (dr, dc) in offsets {
                let r2 = r + dr, c2 = c + dc
                if r2 >= 0 && r2 < size && c2 >= 0 && c2 < size {
                    pairs.append((r * size + c, r2 * size + c2))
                }
            }
        } }
        return pairs
    }

    struct Context {
        let size: Int
        let units: [[Int]]
        let peers: [Set<Int>]
        let cages: [Cage]
        let cageOf: [Int]
        let marks: [Mark]
        let marksOf: [[Int]]
    }

    static func context(variant: SudokuVariant, size: Int, regions: [Int], cages: [Cage], marks: [Mark]) -> Context {
        let allUnits = units(variant: variant, size: size, regions: regions)
        var peers = [Set<Int>](repeating: [], count: size * size)
        for unit in allUnits { for cell in unit { peers[cell].formUnion(unit) } }
        for (a, b) in forbiddenPairs(variant: variant, size: size) {
            peers[a].insert(b); peers[b].insert(a)
        }
        var cageOf = [Int](repeating: -1, count: size * size)
        for (idx, cage) in cages.enumerated() {
            for cell in cage.cells { cageOf[cell] = idx; peers[cell].formUnion(cage.cells) }
        }
        for i in peers.indices { peers[i].remove(i) }
        var marksOf = [[Int]](repeating: [], count: size * size)
        for (idx, mark) in marks.enumerated() { marksOf[mark.a].append(idx); marksOf[mark.b].append(idx) }
        return Context(size: size, units: allUnits, peers: peers, cages: cages, cageOf: cageOf, marks: marks, marksOf: marksOf)
    }

    static func candidates(board: [Int], cell: Int, ctx: Context) -> [Int] {
        var used = Set<Int>()
        for peer in ctx.peers[cell] where board[peer] != 0 { used.insert(board[peer]) }
        var result: [Int] = []
        for digit in 1...ctx.size where !used.contains(digit) {
            if isAllowed(board: board, cell: cell, digit: digit, ctx: ctx) { result.append(digit) }
        }
        return result
    }

    static func isAllowed(board: [Int], cell: Int, digit: Int, ctx: Context) -> Bool {
        for peer in ctx.peers[cell] where board[peer] == digit { return false }
        for markIdx in ctx.marksOf[cell] {
            let mark = ctx.marks[markIdx]
            let other = mark.a == cell ? mark.b : mark.a
            let otherValue = board[other]
            if otherValue != 0 {
                switch mark.kind {
                case .consecutive: if abs(digit - otherValue) != 1 { return false }
                case .greater:
                    if mark.a == cell && digit <= otherValue { return false }
                    if mark.b == cell && otherValue <= digit { return false }
                }
            } else {
                // Muss überhaupt ein Partner existieren?
                switch mark.kind {
                case .consecutive: if digit != 1 && digit != ctx.size { /* Partner existiert */ }
                case .greater:
                    if mark.a == cell && digit == 1 { return false }
                    if mark.b == cell && digit == ctx.size { return false }
                }
            }
        }
        let cageIdx = ctx.cageOf[cell]
        if cageIdx >= 0 {
            let cage = ctx.cages[cageIdx]
            var sum = digit, empty = 0
            for c in cage.cells where c != cell {
                if board[c] == 0 { empty += 1 } else { sum += board[c] }
            }
            if sum > cage.sum { return false }
            if empty == 0 && sum != cage.sum { return false }
            if empty > 0 {
                // Rest muss mit verschiedenen, noch freien Zahlen erreichbar sein (grobe Schranken).
                let rest = cage.sum - sum
                if rest < empty * 1 || rest > empty * ctx.size { return false }
            }
        }
        return true
    }

    // MARK: Solver

    /// Zählt Lösungen bis `limit` (MRV-Backtracking). Gibt Anzahl und erste Lösung zurück.
    public static func solve(board input: [Int], variant: SudokuVariant, size: Int, regions: [Int],
                             cages: [Cage] = [], marks: [Mark] = [], limit: Int = 2) -> (count: Int, solution: [Int]?) {
        let ctx = context(variant: variant, size: size, regions: regions, cages: cages, marks: marks)
        var board = input
        // Vorgaben auf Widersprüche prüfen
        for i in board.indices where board[i] != 0 {
            let value = board[i]; board[i] = 0
            let ok = isAllowed(board: board, cell: i, digit: value, ctx: ctx)
            board[i] = value
            if !ok { return (0, nil) }
        }
        var count = 0
        var first: [Int]? = nil
        func search() {
            if count >= limit { return }
            var best = -1, bestCandidates: [Int] = []
            for i in board.indices where board[i] == 0 {
                let cands = candidates(board: board, cell: i, ctx: ctx)
                if cands.isEmpty { return }
                if best == -1 || cands.count < bestCandidates.count {
                    best = i; bestCandidates = cands
                    if cands.count == 1 { break }
                }
            }
            if best == -1 {
                count += 1
                if first == nil { first = board }
                return
            }
            for digit in bestCandidates {
                board[best] = digit
                search()
                board[best] = 0
                if count >= limit { return }
            }
        }
        search()
        return (count, first)
    }

    public static func isValidSolution(_ board: [Int], variant: SudokuVariant, size: Int, regions: [Int],
                                       cages: [Cage] = [], marks: [Mark] = []) -> Bool {
        guard board.count == size * size, board.allSatisfy({ $0 >= 1 && $0 <= size }) else { return false }
        let ctx = context(variant: variant, size: size, regions: regions, cages: cages, marks: marks)
        for unit in ctx.units {
            if Set(unit.map { board[$0] }).count != size { return false }
        }
        for i in board.indices {
            for peer in ctx.peers[i] where board[peer] == board[i] { return false }
        }
        for mark in marks {
            switch mark.kind {
            case .consecutive: if abs(board[mark.a] - board[mark.b]) != 1 { return false }
            case .greater: if board[mark.a] <= board[mark.b] { return false }
            }
        }
        for cage in cages {
            if cage.cells.reduce(0, { $0 + board[$1] }) != cage.sum { return false }
            if Set(cage.cells.map { board[$0] }).count != cage.cells.count { return false }
        }
        return true
    }

    // MARK: Generierung

    static func filledBoard(variant: SudokuVariant, size: Int, regions: [Int], cages: [Cage], marks: [Mark],
                            rng: inout SeededRNG) -> [Int]? {
        let ctx = context(variant: variant, size: size, regions: regions, cages: cages, marks: marks)
        var board = [Int](repeating: 0, count: size * size)
        var nodes = 0
        func search() -> Bool {
            nodes += 1
            if nodes > 200_000 { return false }
            var best = -1, bestCandidates: [Int] = []
            for i in board.indices where board[i] == 0 {
                let cands = candidates(board: board, cell: i, ctx: ctx)
                if cands.isEmpty { return false }
                if best == -1 || cands.count < bestCandidates.count {
                    best = i; bestCandidates = cands
                    if cands.count == 1 { break }
                }
            }
            if best == -1 { return true }
            for digit in bestCandidates.shuffled(using: &rng) {
                board[best] = digit
                if search() { return true }
                board[best] = 0
            }
            return false
        }
        return search() ? board : nil
    }

    /// Unregelmäßige Jigsaw-Regionen: 9 Regionen à 9 Zellen per Wachstum.
    static func jigsawRegions(rng: inout SeededRNG) -> [Int] {
        for _ in 0..<200 {
            var regions = [Int](repeating: -1, count: 81)
            var seeds = Array(0..<81).shuffled(using: &rng)
            var frontier: [[Int]] = []
            for region in 0..<9 {
                let seed = seeds.removeFirst()
                regions[seed] = region
                frontier.append([seed])
            }
            var sizes = [Int](repeating: 1, count: 9)
            var stuck = false
            while sizes.contains(where: { $0 < 9 }) {
                var progressed = false
                for region in Array(0..<9).shuffled(using: &rng) where sizes[region] < 9 {
                    var options: [Int] = []
                    for cell in 0..<81 where regions[cell] == region {
                        let r = cell / 9, c = cell % 9
                        for (dr, dc) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                            let r2 = r + dr, c2 = c + dc
                            if r2 >= 0 && r2 < 9 && c2 >= 0 && c2 < 9 && regions[r2 * 9 + c2] == -1 {
                                options.append(r2 * 9 + c2)
                            }
                        }
                    }
                    if let pick = options.randomElement(using: &rng) {
                        regions[pick] = region; sizes[region] += 1; progressed = true
                    }
                }
                if !progressed { stuck = true; break }
            }
            if !stuck && sizes.allSatisfy({ $0 == 9 }) { return regions }
        }
        return defaultRegions(size: 9)
    }

    /// Käfig-Zerlegung für Killer (2–4 Zellen, zusammenhängend).
    static func makeCages(solution: [Int], rng: inout SeededRNG) -> [Cage] {
        var assigned = [Bool](repeating: false, count: 81)
        var cages: [Cage] = []
        for start in Array(0..<81).shuffled(using: &rng) where !assigned[start] {
            var cells = [start]; assigned[start] = true
            let target = [2, 2, 3, 3, 4].randomElement(using: &rng) ?? 3
            while cells.count < target {
                var options: [Int] = []
                for cell in cells {
                    let r = cell / 9, c = cell % 9
                    for (dr, dc) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                        let r2 = r + dr, c2 = c + dc
                        if r2 >= 0 && r2 < 9 && c2 >= 0 && c2 < 9 {
                            let idx = r2 * 9 + c2
                            if !assigned[idx] && !cells.contains(where: { solution[$0] == solution[idx] }) {
                                options.append(idx)
                            }
                        }
                    }
                }
                guard let pick = options.randomElement(using: &rng) else { break }
                cells.append(pick); assigned[pick] = true
            }
            cages.append(Cage(cells: cells.sorted(), sum: cells.reduce(0) { $0 + solution[$1] }))
        }
        return cages
    }

    public static func generate(variant: SudokuVariant, difficulty: Difficulty, seed: UInt64) -> Puzzle {
        var rng = SeededRNG(seed: seed &+ UInt64(variant.rawValue.count * 131) &+ UInt64(difficulty.rawValue * 17))
        let size = variant.size
        for _ in 0..<60 {
            let regions = variant == .jigsaw ? jigsawRegions(rng: &rng) : defaultRegions(size: size)
            guard let solution = filledBoard(variant: variant, size: size, regions: regions, cages: [], marks: [], rng: &rng) else { continue }
            var cages: [Cage] = []
            var marks: [Mark] = []
            if variant == .killer { cages = makeCages(solution: solution, rng: &rng) }
            if variant == .consecutive || variant == .greaterThan {
                var adjacent: [(Int, Int)] = []
                for r in 0..<9 { for c in 0..<9 {
                    if c < 8 { adjacent.append((r * 9 + c, r * 9 + c + 1)) }
                    if r < 8 { adjacent.append((r * 9 + c, (r + 1) * 9 + c)) }
                } }
                for (a, b) in adjacent.shuffled(using: &rng) {
                    if variant == .consecutive && abs(solution[a] - solution[b]) == 1 && marks.count < 28 {
                        marks.append(Mark(a: a, b: b, kind: .consecutive))
                    }
                    if variant == .greaterThan && marks.count < 36 {
                        marks.append(solution[a] > solution[b]
                            ? Mark(a: a, b: b, kind: .greater)
                            : Mark(a: b, b: a, kind: .greater))
                    }
                }
            }
            // Löcher graben, Eindeutigkeit erhalten
            var givens = solution
            let target = max(size, Int(Double(size * size) * difficulty.givenFraction))
            var order = Array(0..<(size * size)).shuffled(using: &rng)
            if variant == .killer { order.sort { _, _ in rng.next() % 2 == 0 } }
            var remaining = size * size
            for cell in order {
                if remaining <= target { break }
                let backup = givens[cell]
                givens[cell] = 0
                let result = solve(board: givens, variant: variant, size: size, regions: regions,
                                   cages: cages, marks: marks, limit: 2)
                if result.count != 1 { givens[cell] = backup } else { remaining -= 1 }
            }
            // Killer darf sehr wenige Vorgaben haben; sonst Mindestzahl erzwingen
            let minimum = variant == .killer ? 0 : target / 2
            if remaining >= minimum {
                return Puzzle(variant: variant, difficulty: difficulty, size: size, givens: givens,
                              solution: solution, regions: regions, cages: cages, marks: marks, seed: seed)
            }
        }
        // Fallback: klassisches leichtes Rätsel (sollte praktisch nie passieren)
        let regions = defaultRegions(size: size)
        let solution = filledBoard(variant: .classic, size: size, regions: regions, cages: [], marks: [], rng: &rng)
            ?? Array(repeating: 0, count: size * size)
        return Puzzle(variant: variant, difficulty: difficulty, size: size, givens: solution,
                      solution: solution, regions: regions, cages: [], marks: [], seed: seed)
    }

    // MARK: Hinweise

    public static func hint(board: [Int], puzzle: Puzzle) -> Hint? {
        let size = puzzle.size
        let ctx = context(variant: puzzle.variant, size: size, regions: puzzle.regions, cages: puzzle.cages, marks: puzzle.marks)
        func pos(_ i: Int) -> String { "Zeile \(i / size + 1), Spalte \(i % size + 1)" }
        // Fehler zuerst
        for i in board.indices where board[i] != 0 && board[i] != puzzle.solution[i] {
            return Hint(title: "Fehler gefunden",
                        explanation: "In \(pos(i)) steht eine \(label(board[i], size: size)), die nicht zur eindeutigen Lösung passt. Richtig wäre die \(label(puzzle.solution[i], size: size)).",
                        cell: i, digit: puzzle.solution[i], eliminations: [])
        }
        let cand: [[Int]] = board.indices.map { board[$0] == 0 ? candidates(board: board, cell: $0, ctx: ctx) : [] }
        // Naked Single
        for i in board.indices where board[i] == 0 && cand[i].count == 1 {
            let d = cand[i][0]
            return Hint(title: "Naked Single",
                        explanation: "In \(pos(i)) bleibt nur ein Kandidat übrig: die \(label(d, size: size)). Alle anderen Zahlen kommen in Zeile, Spalte oder Block bereits vor.",
                        cell: i, digit: d, eliminations: [])
        }
        // Hidden Single
        for unit in ctx.units {
            for d in 1...size where !unit.contains(where: { board[$0] == d }) {
                let places = unit.filter { board[$0] == 0 && cand[$0].contains(d) }
                if places.count == 1 {
                    let i = places[0]
                    return Hint(title: "Hidden Single",
                                explanation: "Die \(label(d, size: size)) kann in dieser Einheit nur noch in \(pos(i)) stehen – überall sonst ist sie ausgeschlossen.",
                                cell: i, digit: d, eliminations: [])
                }
            }
        }
        // Naked Pair
        for unit in ctx.units {
            let pairs = unit.filter { board[$0] == 0 && cand[$0].count == 2 }
            for x in pairs.indices { for y in pairs.indices where y > x {
                let a = pairs[x], b = pairs[y]
                if cand[a] == cand[b] {
                    var eliminations: [(cell: Int, digit: Int)] = []
                    for cell in unit where cell != a && cell != b && board[cell] == 0 {
                        for d in cand[a] where cand[cell].contains(d) { eliminations.append((cell, d)) }
                    }
                    if !eliminations.isEmpty {
                        return Hint(title: "Naked Pair",
                                    explanation: "Die Felder \(pos(a)) und \(pos(b)) enthalten beide nur \(cand[a].map { label($0, size: size) }.joined(separator: " und ")). Diese beiden Zahlen kannst du in der übrigen Einheit als Notizen streichen.",
                                    cell: a, digit: 0, eliminations: eliminations)
                    }
                }
            } }
        }
        // Hidden Pair
        for unit in ctx.units {
            for d1 in 1..<size { for d2 in (d1 + 1)...size {
                let places1 = unit.filter { board[$0] == 0 && cand[$0].contains(d1) }
                let places2 = unit.filter { board[$0] == 0 && cand[$0].contains(d2) }
                if places1.count == 2 && places1 == places2 {
                    var eliminations: [(cell: Int, digit: Int)] = []
                    for cell in places1 {
                        for d in cand[cell] where d != d1 && d != d2 { eliminations.append((cell, d)) }
                    }
                    if !eliminations.isEmpty {
                        return Hint(title: "Hidden Pair",
                                    explanation: "Die Zahlen \(label(d1, size: size)) und \(label(d2, size: size)) passen in dieser Einheit nur in \(pos(places1[0])) und \(pos(places1[1])). Alle anderen Kandidaten dort kannst du streichen.",
                                    cell: places1[0], digit: 0, eliminations: eliminations)
                    }
                }
            } }
        }
        // Coach 2.0: fortgeschrittene Techniken (alle Eliminierungen sind
        // logisch erzwungen und werden per Sicherheitstest geprüft).
        if let hint = nakedTripleHint(board: board, cand: cand, units: ctx.units, size: size) { return hint }
        if let hint = hiddenTripleHint(board: board, cand: cand, units: ctx.units, size: size) { return hint }
        if let hint = pointingHint(board: board, cand: cand, size: size, regions: puzzle.regions) { return hint }
        if let hint = boxLineHint(board: board, cand: cand, size: size, regions: puzzle.regions) { return hint }
        if let hint = xWingHint(board: board, cand: cand, size: size) { return hint }
        if let hint = yWingHint(board: board, cand: cand, peers: ctx.peers, size: size) { return hint }
        if let hint = swordfishHint(board: board, cand: cand, size: size) { return hint }
        // Letzter Ausweg
        var best = -1, bestCount = Int.max
        for i in board.indices where board[i] == 0 && cand[i].count < bestCount {
            best = i; bestCount = cand[i].count
        }
        guard best >= 0 else { return nil }
        return Hint(title: "Letzter Ausweg",
                    explanation: "Gerade greift keine einfache Technik. In \(pos(best)) bleiben \(cand[best].map { label($0, size: size) }.joined(separator: ", ")) übrig – die eindeutige Lösung entscheidet sich für die \(label(puzzle.solution[best], size: size)).",
                    cell: best, digit: puzzle.solution[best], eliminations: [])
    }

    // MARK: Coach-2.0-Techniken (interne Helfer, direkt testbar)

    static func positionName(_ i: Int, size: Int) -> String {
        "Zeile \(i / size + 1), Spalte \(i % size + 1)"
    }

    /// Drei Felder einer Einheit teilen sich exakt drei Kandidaten.
    static func nakedTripleHint(board: [Int], cand: [[Int]], units: [[Int]], size: Int) -> Hint? {
        for unit in units {
            let cells = unit.filter { board[$0] == 0 && (2...3).contains(cand[$0].count) }
            guard cells.count >= 3 else { continue }
            for a in cells.indices { for b in cells.indices where b > a { for c in cells.indices where c > b {
                let trio = [cells[a], cells[b], cells[c]]
                let union = Set(trio.flatMap { cand[$0] })
                guard union.count == 3 else { continue }
                var eliminations: [(cell: Int, digit: Int)] = []
                for cell in unit where board[cell] == 0 && !trio.contains(cell) {
                    for d in union.sorted() where cand[cell].contains(d) { eliminations.append((cell, d)) }
                }
                if !eliminations.isEmpty {
                    let digits = union.sorted().map { label($0, size: size) }.joined(separator: ", ")
                    return Hint(title: "Naked Triple",
                                explanation: "Die Felder \(trio.map { positionName($0, size: size) }.joined(separator: "; ")) enthalten zusammen nur die Kandidaten \(digits). Diese drei Zahlen kannst du in der übrigen Einheit als Notizen streichen.",
                                cell: trio[0], digit: 0, eliminations: eliminations)
                }
            } } }
        }
        return nil
    }

    /// Drei Zahlen passen in einer Einheit nur in dieselben drei Felder.
    static func hiddenTripleHint(board: [Int], cand: [[Int]], units: [[Int]], size: Int) -> Hint? {
        for unit in units {
            for d1 in 1...size { for d2 in 1...size where d2 > d1 { for d3 in 1...size where d3 > d2 {
                let digits = [d1, d2, d3]
                let places = unit.filter { cell in
                    board[cell] == 0 && digits.contains(where: { cand[cell].contains($0) })
                }
                guard places.count == 3 else { continue }
                // Jede der drei Zahlen muss in diesen Feldern überhaupt vorkommen.
                guard digits.allSatisfy({ d in places.contains(where: { cand[$0].contains(d) }) }) else { continue }
                var eliminations: [(cell: Int, digit: Int)] = []
                for cell in places {
                    for d in cand[cell] where !digits.contains(d) { eliminations.append((cell, d)) }
                }
                if !eliminations.isEmpty {
                    return Hint(title: "Hidden Triple",
                                explanation: "Die Zahlen \(digits.map { label($0, size: size) }.joined(separator: ", ")) passen in dieser Einheit nur in \(places.map { positionName($0, size: size) }.joined(separator: "; ")). Alle anderen Kandidaten dort kannst du streichen.",
                                cell: places[0], digit: 0, eliminations: eliminations)
                }
            } } }
        }
        return nil
    }

    /// Zahl liegt in einer Region nur in einer Zeile/Spalte (Pointing Pair/Triple).
    static func pointingHint(board: [Int], cand: [[Int]], size: Int, regions: [Int]) -> Hint? {
        for region in Set(regions).sorted() {
            let regionCells = (0..<(size * size)).filter { regions[$0] == region }
            for d in 1...size {
                let places = regionCells.filter { board[$0] == 0 && cand[$0].contains(d) }
                guard (2...3).contains(places.count) else { continue }
                let rows = Set(places.map { $0 / size })
                let cols = Set(places.map { $0 % size })
                var eliminations: [(cell: Int, digit: Int)] = []
                var lineName = ""
                if rows.count == 1, let row = rows.first {
                    lineName = "Zeile \(row + 1)"
                    for col in 0..<size {
                        let cell = row * size + col
                        if regions[cell] != region && board[cell] == 0 && cand[cell].contains(d) {
                            eliminations.append((cell, d))
                        }
                    }
                } else if cols.count == 1, let col = cols.first {
                    lineName = "Spalte \(col + 1)"
                    for row in 0..<size {
                        let cell = row * size + col
                        if regions[cell] != region && board[cell] == 0 && cand[cell].contains(d) {
                            eliminations.append((cell, d))
                        }
                    }
                }
                if !eliminations.isEmpty {
                    return Hint(title: places.count == 2 ? "Pointing Pair" : "Pointing Triple",
                                explanation: "Die \(label(d, size: size)) kann in diesem Block nur in \(lineName) stehen (\(places.map { positionName($0, size: size) }.joined(separator: "; "))). Streiche sie in \(lineName) außerhalb des Blocks.",
                                cell: places[0], digit: 0, eliminations: eliminations)
                }
            }
        }
        return nil
    }

    /// Zahl kann in einer Zeile/Spalte nur innerhalb einer Region stehen.
    static func boxLineHint(board: [Int], cand: [[Int]], size: Int, regions: [Int]) -> Hint? {
        for line in 0..<size {
            for isRow in [true, false] {
                let lineCells = (0..<size).map { isRow ? line * size + $0 : $0 * size + line }
                for d in 1...size {
                    let places = lineCells.filter { board[$0] == 0 && cand[$0].contains(d) }
                    guard (2...3).contains(places.count) else { continue }
                    let regionSet = Set(places.map { regions[$0] })
                    guard regionSet.count == 1, let region = regionSet.first else { continue }
                    var eliminations: [(cell: Int, digit: Int)] = []
                    for cell in 0..<(size * size)
                    where regions[cell] == region && !lineCells.contains(cell)
                        && board[cell] == 0 && cand[cell].contains(d) {
                        eliminations.append((cell, d))
                    }
                    if !eliminations.isEmpty {
                        return Hint(title: "Box/Line-Reduktion",
                                    explanation: "Die \(label(d, size: size)) kann in \(isRow ? "Zeile" : "Spalte") \(line + 1) nur innerhalb eines Blocks stehen. Streiche sie in den übrigen Feldern dieses Blocks.",
                                    cell: places[0], digit: 0, eliminations: eliminations)
                    }
                }
            }
        }
        return nil
    }

    /// X-Wing: Zahl steht in zwei Zeilen je genau zweimal in denselben Spalten
    /// (oder umgekehrt) – in diesen Spalten/Zeilen sonst streichen.
    static func xWingHint(board: [Int], cand: [[Int]], size: Int) -> Hint? {
        for d in 1...size {
            for transposed in [false, true] {
                // places[line] = Positionen (Spalten bzw. Zeilen) mit Kandidat d
                let places: [[Int]] = (0..<size).map { line in
                    (0..<size).filter { other in
                        let cell = transposed ? other * size + line : line * size + other
                        return board[cell] == 0 && cand[cell].contains(d)
                    }
                }
                for l1 in 0..<size where places[l1].count == 2 {
                    for l2 in 0..<size where l2 > l1 && places[l2] == places[l1] {
                        var eliminations: [(cell: Int, digit: Int)] = []
                        for line in 0..<size where line != l1 && line != l2 {
                            for other in places[l1] {
                                let cell = transposed ? line * size + other : line * size + other
                                // cell: Zeile=line/Spalte=other bzw. Zeile=other/Spalte=line
                                let target = transposed ? other * size + line : cell
                                if board[target] == 0 && cand[target].contains(d) {
                                    eliminations.append((target, d))
                                }
                            }
                        }
                        if !eliminations.isEmpty {
                            let corner = transposed ? places[l1][0] * size + l1 : l1 * size + places[l1][0]
                            return Hint(title: "X-Wing",
                                        explanation: "Die \(label(d, size: size)) bildet in \(transposed ? "Spalten" : "Zeilen") \(l1 + 1) und \(l2 + 1) ein Rechteck (X-Wing): Sie steht in beiden \(transposed ? "Spalten" : "Zeilen") nur in denselben \(transposed ? "Zeilen" : "Spalten") \(places[l1][0] + 1) und \(places[l1][1] + 1). In diesen \(transposed ? "Zeilen" : "Spalten") kannst du die \(label(d, size: size)) überall sonst streichen.",
                                        cell: corner, digit: 0, eliminations: eliminations)
                        }
                    }
                }
            }
        }
        return nil
    }

    /// Swordfish: X-Wing-Erweiterung auf drei Zeilen/Spalten und drei Spalten/Zeilen.
    static func swordfishHint(board: [Int], cand: [[Int]], size: Int) -> Hint? {
        for d in 1...size {
            for transposed in [false, true] {
                let places: [[Int]] = (0..<size).map { line in
                    (0..<size).filter { other in
                        let cell = transposed ? other * size + line : line * size + other
                        return board[cell] == 0 && cand[cell].contains(d)
                    }
                }
                let lines = (0..<size).filter { (2...3).contains(places[$0].count) }
                guard lines.count >= 3 else { continue }
                for a in lines.indices { for b in lines.indices where b > a { for c in lines.indices where c > b {
                    let trio = [lines[a], lines[b], lines[c]]
                    let union = Set(trio.flatMap { places[$0] })
                    guard union.count == 3 else { continue }
                    var eliminations: [(cell: Int, digit: Int)] = []
                    for line in 0..<size where !trio.contains(line) {
                        for other in union.sorted() {
                            let target = transposed ? other * size + line : line * size + other
                            if board[target] == 0 && cand[target].contains(d) {
                                eliminations.append((target, d))
                            }
                        }
                    }
                    if !eliminations.isEmpty {
                        let corner = transposed ? places[trio[0]][0] * size + trio[0]
                                                : trio[0] * size + places[trio[0]][0]
                        return Hint(title: "Swordfish",
                                    explanation: "Die \(label(d, size: size)) bildet in \(transposed ? "Spalten" : "Zeilen") \(trio.map { String($0 + 1) }.joined(separator: ", ")) einen Swordfish: Sie kommt dort nur in den \(transposed ? "Zeilen" : "Spalten") \(union.sorted().map { String($0 + 1) }.joined(separator: ", ")) vor. In diesen \(transposed ? "Zeilen" : "Spalten") kannst du die \(label(d, size: size)) überall sonst streichen.",
                                    cell: corner, digit: 0, eliminations: eliminations)
                    }
                } } }
            }
        }
        return nil
    }

    /// Y-Wing: Drehpunkt {a,b}, Flügel {a,c} und {b,c} sehen den Drehpunkt –
    /// c kann in Feldern gestrichen werden, die beide Flügel sehen.
    static func yWingHint(board: [Int], cand: [[Int]], peers: [Set<Int>], size: Int) -> Hint? {
        let bivalue = board.indices.filter { board[$0] == 0 && cand[$0].count == 2 }
        for pivot in bivalue {
            let a = cand[pivot][0], b = cand[pivot][1]
            let wingsA = bivalue.filter { $0 != pivot && peers[pivot].contains($0) && cand[$0].contains(a) && !cand[$0].contains(b) }
            let wingsB = bivalue.filter { $0 != pivot && peers[pivot].contains($0) && cand[$0].contains(b) && !cand[$0].contains(a) }
            for wingA in wingsA {
                guard let c = cand[wingA].first(where: { $0 != a }) else { continue }
                for wingB in wingsB where cand[wingB].contains(c) {
                    var eliminations: [(cell: Int, digit: Int)] = []
                    for cell in board.indices
                    where cell != pivot && cell != wingA && cell != wingB && board[cell] == 0
                        && cand[cell].contains(c)
                        && peers[wingA].contains(cell) && peers[wingB].contains(cell) {
                        eliminations.append((cell, c))
                    }
                    if !eliminations.isEmpty {
                        return Hint(title: "Y-Wing",
                                    explanation: "Drehpunkt \(positionName(pivot, size: size)) enthält {\(label(a, size: size)), \(label(b, size: size))}, die Flügel \(positionName(wingA, size: size)) und \(positionName(wingB, size: size)) teilen sich die \(label(c, size: size)). Egal was im Drehpunkt steht: Einer der Flügel wird die \(label(c, size: size)) – streiche sie in Feldern, die beide Flügel sehen.",
                                    cell: pivot, digit: 0, eliminations: eliminations)
                    }
                }
            }
        }
        return nil
    }

    public static func label(_ digit: Int, size: Int) -> String {
        if digit <= 9 { return String(digit) }
        return String(UnicodeScalar(UInt8(64 + digit - 9))) // 10 -> A … 16 -> G
    }

    /// Alle gültigen Zahlen-Kombinationen für einen Killer-Käfig (verschieden, Summe = cage.sum).
    public static func cageCombinations(cage: Cage, size: Int = 9) -> [[Int]] {
        var result: [[Int]] = []
        func search(start: Int, chosen: [Int], sum: Int) {
            if chosen.count == cage.cells.count {
                if sum == cage.sum { result.append(chosen) }
                return
            }
            guard start <= size else { return }
            for d in start...size {
                if sum + d > cage.sum { break }
                search(start: d + 1, chosen: chosen + [d], sum: sum + d)
            }
        }
        search(start: 1, chosen: [], sum: 0)
        return result
    }
}
