import SwiftUI

struct GameView: View {
    @EnvironmentObject var game: GameViewModel
    @State private var showRule = false
    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var layout: LayoutStyle { game.layoutStyle }

    var body: some View {
        ScrollView {
            VStack(spacing: layout == .zen ? 8 : 12) {
                if let puzzle = game.puzzle {
                    gameContent(puzzle: puzzle)
                } else {
                    Text("Kein aktives Spiel").font(.headline)
                    Button("Quick-Play starten") { game.quickPlay() }
                        .buttonStyle(.borderedProminent)
                }
            }
            .padding(layout == .zen ? 4 : 16)
        }
        .background(backgroundView)
        .onReceive(timer) { _ in
            if game.puzzle != nil && !game.paused && !game.finished && !game.gameOver {
                game.seconds += 1
            }
        }
        .alert("Geschafft!", isPresented: $game.finished) {
            Button("Neues Spiel") { game.quickPlay() }
            Button("OK", role: .cancel) { }
        } message: {
            Text(winMessage)
        }
        .alert("Spiel vorbei", isPresented: $game.gameOver) {
            Button("Nochmal") { game.quickPlay() }
            Button("OK", role: .cancel) { }
        } message: {
            Text("Das Fehlerlimit ist erreicht. Kopf hoch – das nächste Rätsel wartet.")
        }
        .sheet(isPresented: $showRule) {
            if let puzzle = game.puzzle {
                VStack(spacing: 16) {
                    Text(puzzle.variant.name).font(.title.bold())
                    VariantPreview(variant: puzzle.variant)
                        .frame(width: 180, height: 180)
                    Text(puzzle.variant.rule).multilineTextAlignment(.center)
                    Button("Verstanden") { showRule = false }.buttonStyle(.borderedProminent)
                }
                .padding()
                .presentationDetents([.medium])
            }
        }
        .overlay(alignment: .bottom) {
            if let toast = game.toast {
                Text(toast)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.bottom, 24)
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { game.toast = nil }
                    }
            }
        }
    }

    private var winMessage: String {
        var text = "Zeit \(GameViewModel.timeString(game.seconds)) · Fehler \(game.mistakes) · Hinweise \(game.hintsUsed)\n+\(game.lastWinPoints) Punkte"
        if game.isBossGame { text += " (inkl. \(SundayBoss.bonusPoints) Boss-Bonus)" }
        if game.twoPlayer {
            if let winner = TwoPlayerScoring.winner(scores: game.playerScores) {
                text += "\n\(winner == 0 ? game.playerName : "Spieler 2") gewinnt \(game.playerScores[0]) : \(game.playerScores[1])"
            } else {
                text += "\nUnentschieden \(game.playerScores[0]) : \(game.playerScores[1])"
            }
        }
        return text
    }

    // MARK: Layouts (Layout-Studio)

    @ViewBuilder
    private func gameContent(puzzle: Puzzle) -> some View {
        switch layout {
        case .modern:
            header
            variantButton(puzzle: puzzle)
            ProgressView(value: game.progress).tint(game.theme.accent)
            chipsRow
            if game.twoPlayer { twoPlayerBar }
            BoardView()
            if puzzle.variant == .killer { killerBar(puzzle: puzzle) }
            tools
            numberPad
            if let hint = game.lastHint { hintPanel(hint) }
        case .zen:
            zenHeader
            if game.twoPlayer { twoPlayerBar }
            BoardView()
            numberPad
            zenTools
            if let hint = game.lastHint { hintPanel(hint) }
        case .cockpit:
            header
            HStack {
                variantButton(puzzle: puzzle)
                Spacer()
                chipsRow
            }
            if game.twoPlayer { twoPlayerBar }
            BoardView()
            numberPad
            cockpitTools
            if puzzle.variant == .killer { killerBar(puzzle: puzzle) }
            if let hint = game.lastHint { hintPanel(hint) }
        case .newspaper:
            newspaperMasthead(puzzle: puzzle)
            if game.twoPlayer { twoPlayerBar }
            BoardView()
            newspaperTools
            numberPad
            if puzzle.variant == .killer { killerBar(puzzle: puzzle) }
            if let hint = game.lastHint { hintPanel(hint) }
        }
    }

    private var backgroundView: some View {
        ZStack {
            (layout == .newspaper
                ? Color(red: 0.94, green: 0.90, blue: 0.81)
                : game.theme.background).ignoresSafeArea()
            if layout == .modern || layout == .cockpit,
               let image = game.theme.backgroundImage,
               let path = Bundle.main.path(forResource: image, ofType: "jpg", inDirectory: "Themes")
                ?? Bundle.main.path(forResource: image, ofType: "jpg"),
               let uiImage = UIImage(contentsOfFile: path) {
                Image(uiImage: uiImage)
                    .resizable().scaledToFill()
                    .opacity(0.35)
                    .ignoresSafeArea()
            }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading) {
                Text("Lumvero Sudoku").font(.title2.bold())
                Text("Level \(game.stats.level) · \(game.stats.rankTitle)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            pill(GameViewModel.timeString(game.seconds), "timer")
            pill("\(game.mistakes)\(game.mistakeLimit.map { "/\($0)" } ?? "")", "xmark.octagon",
                 tint: game.mistakes > 0 ? .red : nil)
            Button {
                game.paused.toggle()
            } label: {
                Image(systemName: game.paused ? "play.fill" : "pause.fill")
                    .font(.subheadline.bold())
                    .frame(width: 36, height: 36)
                    .background(game.theme.accent.gradient, in: Circle())
                    .foregroundStyle(.white)
            }
            .accessibilityLabel(game.paused ? "Weiter" : "Pause")
        }
        .foregroundStyle(game.theme.text)
    }

    private func pill(_ text: String, _ icon: String, tint: Color? = nil) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.caption.bold())
            Text(text).font(.subheadline.weight(.semibold)).monospacedDigit()
        }
        .foregroundStyle(tint ?? game.theme.text)
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(game.theme.surface.opacity(0.85), in: Capsule())
    }

    private var zenHeader: some View {
        HStack {
            Text(GameViewModel.timeString(game.seconds))
                .font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
            Spacer()
            if game.mistakes > 0 {
                Text("Fehler \(game.mistakes)").font(.subheadline).foregroundStyle(.secondary)
            }
            Button {
                game.paused.toggle()
            } label: {
                Image(systemName: game.paused ? "play.fill" : "pause.fill")
            }
            .accessibilityLabel(game.paused ? "Weiter" : "Pause")
        }
        .foregroundStyle(game.theme.text)
        .padding(.horizontal, 8)
    }

    private func newspaperMasthead(puzzle: Puzzle) -> some View {
        VStack(spacing: 4) {
            Text("Lumvero Sudoku")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
            Text("\(puzzle.variant.name) · \(puzzle.difficulty.name) · \(game.mode.name)"
                 + (game.isBossGame ? " · Sonntags-Boss" : ""))
                .font(.system(.subheadline, design: .serif))
                .italic()
            HStack {
                Text("Zeit \(GameViewModel.timeString(game.seconds))")
                Spacer()
                Text("Fehler \(game.mistakes)")
                Spacer()
                Button(game.paused ? "Weiter" : "Pause") { game.paused.toggle() }
            }
            .font(.system(.footnote, design: .serif))
            Rectangle().fill(Color(white: 0.10)).frame(height: 2)
            Rectangle().fill(Color(white: 0.10)).frame(height: 0.7)
        }
        .foregroundStyle(Color(white: 0.10))
    }

    private func variantButton(puzzle: Puzzle) -> some View {
        Button {
            showRule = true
        } label: {
            Label("\(puzzle.variant.name) · \(puzzle.difficulty.name) · \(game.mode.name)"
                  + (game.isBossGame ? " · Boss" : ""),
                  systemImage: game.isBossGame ? "crown.fill" : "info.circle")
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
        }
        .buttonStyle(.bordered)
    }

    private var chipsRow: some View {
        HStack(spacing: 12) {
            if game.flowMultiplier > 1 {
                Label("Flow x\(game.flowMultiplier)", systemImage: "flame.fill")
                    .font(.headline).foregroundStyle(.orange)
            }
            if game.bonusPoints > 0 {
                Label("Bonus +\(game.bonusPoints)", systemImage: "sparkles")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.orange)
            }
            if game.isBossGame {
                Label("Boss +\(SundayBoss.bonusPoints)", systemImage: "crown.fill")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.orange)
            }
            if game.mistakeShields > 0 {
                Label("\(game.mistakeShields)", systemImage: "shield.fill")
                    .font(.subheadline).foregroundStyle(.blue)
            }
            if game.hintVouchers > 0 {
                Label("\(game.hintVouchers)", systemImage: "lightbulb.fill")
                    .font(.subheadline).foregroundStyle(.yellow)
            }
            Spacer()
        }
    }

    private var twoPlayerBar: some View {
        HStack(spacing: 12) {
            playerChip(name: game.playerName, score: game.playerScores[0], active: game.currentPlayer == 0)
            Text("vs.").font(.caption).foregroundStyle(.secondary)
            playerChip(name: "Spieler 2", score: game.playerScores[1], active: game.currentPlayer == 1)
            Spacer()
            Text("Richtig +\(TwoPlayerScoring.correctPoints) · Falsch \(TwoPlayerScoring.wrongPoints)")
                .font(.caption2).foregroundStyle(.secondary)
        }
    }

    private func playerChip(name: String, score: Int, active: Bool) -> some View {
        Label("\(name): \(score)", systemImage: active ? "person.fill" : "person")
            .font(.subheadline.weight(active ? .bold : .regular))
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(active ? game.theme.accent.opacity(0.35) : game.theme.surface.opacity(0.6),
                        in: Capsule())
            .foregroundStyle(layout == .newspaper ? Color(white: 0.10) : game.theme.text)
    }

    private func killerBar(puzzle: Puzzle) -> some View {
        let cage = game.selected.flatMap { sel in puzzle.cages.first { $0.cells.contains(sel) } }
        return Group {
            if let cage {
                let placed = Set(cage.cells.map { game.board[$0] }.filter { $0 != 0 })
                let combos = SudokuEngine.cageCombinations(cage: cage)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        Text("Käfig \(cage.sum):").font(.subheadline.bold())
                        ForEach(combos.indices, id: \.self) { i in
                            let combo = combos[i]
                            let valid = placed.isSubset(of: Set(combo))
                            Text(combo.map(String.init).joined(separator: "+"))
                                .strikethrough(!valid)
                                .opacity(valid ? 1 : 0.4)
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .background(game.theme.surface, in: Capsule())
                        }
                    }
                }
            }
        }
    }

    // MARK: Werkzeuge je Layout

    private var tools: some View {
        HStack(spacing: 8) {
            toolButton("Rückgängig", "arrow.uturn.backward", height: 48) { game.undo() }
            toolButton("Vor", "arrow.uturn.forward", height: 48) { game.redo() }
            toolButton("Löschen", "eraser.fill", height: 48) { game.erase() }
            toolButton("Notizen", game.notesMode ? "pencil.circle.fill" : "pencil.circle", height: 48) {
                game.notesMode.toggle()
            }
            toolButton("Hinweis", "lightbulb.fill", height: 48) { game.requestHint() }
            toolButton("Kandidaten", "wand.and.stars", height: 48) { game.autoCandidates() }
        }
    }

    /// Cockpit: große Werkzeuge im Daumenbereich unter dem Ziffernblock.
    private var cockpitTools: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            toolButton("Notizen", game.notesMode ? "pencil.circle.fill" : "pencil.circle", height: 60) {
                game.notesMode.toggle()
            }
            toolButton("Auto-Kandidaten", "wand.and.stars", height: 60) { game.autoCandidates() }
            toolButton("Hinweis", "lightbulb.fill", height: 60) { game.requestHint() }
            toolButton("Rückgängig", "arrow.uturn.backward", height: 60) { game.undo() }
            toolButton("Vor", "arrow.uturn.forward", height: 60) { game.redo() }
            toolButton("Löschen", "eraser.fill", height: 60) { game.erase() }
        }
    }

    /// Zen: nur drei reduzierte Symbole.
    private var zenTools: some View {
        HStack(spacing: 28) {
            Button { game.notesMode.toggle() } label: {
                Image(systemName: game.notesMode ? "pencil.circle.fill" : "pencil.circle")
                    .font(.title3)
            }
            .accessibilityLabel("Notizen")
            Button { game.erase() } label: {
                Image(systemName: "eraser").font(.title3)
            }
            .accessibilityLabel("Löschen")
            Button { game.requestHint() } label: {
                Image(systemName: "lightbulb").font(.title3)
            }
            .accessibilityLabel("Hinweis")
        }
        .foregroundStyle(game.theme.text.opacity(0.75))
        .padding(.vertical, 4)
    }

    private var newspaperTools: some View {
        HStack(spacing: 8) {
            newspaperButton("Rückgängig") { game.undo() }
            newspaperButton(game.notesMode ? "Notizen an" : "Notizen") { game.notesMode.toggle() }
            newspaperButton("Löschen") { game.erase() }
            newspaperButton("Hinweis") { game.requestHint() }
        }
    }

    private func newspaperButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(.subheadline, design: .serif))
                .frame(maxWidth: .infinity, minHeight: 40)
        }
        .buttonStyle(.bordered)
        .tint(Color(white: 0.15))
    }

    private func toolButton(_ title: String, _ icon: String, height: CGFloat,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: height > 50 ? 20 : 17, weight: .semibold))
                    .frame(width: height * 0.72, height: height * 0.72)
                    .background(game.theme.surface.opacity(0.85), in: Circle())
                    .overlay(Circle().stroke(game.theme.accent.opacity(0.35), lineWidth: 1))
                Text(title).font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(game.theme.text)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(title)
    }

    // MARK: Ziffernblock (3 Layouts)

    private var numberPad: some View {
        let columns = game.numberPadLayout.columns(size: game.size)
        let height: CGFloat = game.numberPadLayout == .grid ? 58 : 52
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columns), spacing: 6) {
            ForEach(1...game.size, id: \.self) { digit in
                let remaining = game.remainingCount(of: digit)
                Button {
                    game.tapDigit(digit)
                } label: {
                    VStack(spacing: 1) {
                        HStack(spacing: 2) {
                            Text(SudokuEngine.label(digit, size: game.size))
                                .font(layout == .newspaper
                                      ? .system(.title3, design: .serif).weight(.bold)
                                      : .title3.bold())
                                .monospacedDigit()
                            if game.lockedDigit == digit {
                                Image(systemName: "lock.fill").font(.caption2)
                            }
                        }
                        Text(remaining <= 0 ? "✓" : "\(remaining)")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: height)
                    .foregroundStyle(layout == .newspaper ? Color(white: 0.10)
                                     : (game.lockedDigit == digit ? .white : game.theme.text))
                    .background(
                        RoundedRectangle(cornerRadius: layout == .newspaper ? 4 : 12, style: .continuous)
                            .fill(game.lockedDigit == digit ? AnyShapeStyle(game.theme.accent.gradient)
                                  : AnyShapeStyle(layout == .newspaper ? Color.white.opacity(0.6)
                                                  : game.theme.surface.opacity(0.85)))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: layout == .newspaper ? 4 : 12, style: .continuous)
                            .stroke(game.theme.accent.opacity(layout == .newspaper ? 0 : 0.35), lineWidth: 1)
                    )
                    .opacity(remaining <= 0 ? 0.35 : 1)
                }
                .buttonStyle(PressableStyle())
                .simultaneousGesture(TapGesture(count: 2).onEnded {
                    game.toggleLock(digit: digit)
                })
                .accessibilityLabel("Zahl \(SudokuEngine.label(digit, size: game.size)), noch \(max(0, remaining)) übrig")
            }
        }
    }

    private func hintPanel(_ hint: Hint) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(hint.title, systemImage: "lightbulb.fill").font(.headline)
            Text(hint.explanation).font(.subheadline)
            HStack {
                Button(hint.digit != 0 ? "Zahl eintragen" : "Notizen bereinigen") { game.applyHint() }
                    .buttonStyle(.borderedProminent)
                Button("Nur anzeigen") { game.lastHint = nil }
                    .buttonStyle(.bordered)
            }
        }
        .padding()
        .background(game.theme.surface.opacity(0.9), in: RoundedRectangle(cornerRadius: 14))
        .foregroundStyle(game.theme.text)
    }
}

/// Kleine Canvas-Vorschau, die die Sonderregel einer Variante zeigt.
struct VariantPreview: View {
    let variant: SudokuVariant
    var body: some View {
        Canvas { context, size in
            let n = 4
            let cell = size.width / CGFloat(n)
            for r in 0..<n { for c in 0..<n {
                let rect = CGRect(x: CGFloat(c) * cell, y: CGFloat(r) * cell, width: cell, height: cell)
                var fill = Color.gray.opacity(0.12)
                switch variant {
                case .sudokuX where r == c || r + c == n - 1: fill = .blue.opacity(0.35)
                case .hyper where (1...2).contains(r) && (1...2).contains(c): fill = .purple.opacity(0.35)
                case .jigsaw: fill = [Color.blue, .green, .orange, .pink][(r + c) % 4].opacity(0.30)
                case .killer where r < 2 && c < 2: fill = .orange.opacity(0.30)
                default: break
                }
                context.fill(Path(rect), with: .color(fill))
                context.stroke(Path(rect), with: .color(.gray.opacity(0.6)), lineWidth: 1)
            } }
            if variant == .antiKnight || variant == .antiKing {
                let points = variant == .antiKnight
                    ? [CGPoint(x: cell * 0.5, y: cell * 0.5), CGPoint(x: cell * 2.5, y: cell * 1.5)]
                    : [CGPoint(x: cell * 0.5, y: cell * 0.5), CGPoint(x: cell * 1.5, y: cell * 1.5)]
                var path = Path(); path.move(to: points[0]); path.addLine(to: points[1])
                context.stroke(path, with: .color(.red), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
            }
            if variant == .consecutive || variant == .greaterThan {
                let text = Text(variant == .consecutive ? "●" : ">").font(.headline).foregroundColor(.blue)
                context.draw(text, at: CGPoint(x: cell, y: cell * 0.5))
            }
        }
        .background(Color.white.opacity(0.6), in: RoundedRectangle(cornerRadius: 10))
    }
}
