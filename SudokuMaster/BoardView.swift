import SwiftUI

struct BoardView: View {
    @EnvironmentObject var game: GameViewModel
    // Mega 16×16 Zoom (Pinch), Doppeltipp setzt zurück
    @State private var zoomScale: CGFloat = 1
    @State private var lastZoomScale: CGFloat = 1

    private var layout: LayoutStyle { game.layoutStyle }
    private var cornerRadius: CGFloat {
        switch layout {
        case .zen: return 0
        case .newspaper: return 2
        case .modern, .cockpit: return 12
        }
    }
    private var boardSurface: Color {
        switch layout {
        case .newspaper: return Color(red: 0.97, green: 0.94, blue: 0.87)  // Papier
        case .zen: return game.theme.background
        case .modern, .cockpit: return game.theme.surface
        }
    }
    private func lineWidth(major: Bool) -> CGFloat {
        switch layout {
        case .zen: return major ? 1.0 : 0.4
        case .newspaper: return major ? 1.6 : 0.5
        case .cockpit: return major ? 2.4 : 0.8
        case .modern: return major ? 2.0 : 0.7
        }
    }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let cell = side / CGFloat(game.size)
            ZStack {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(boardSurface)
                    .shadow(color: layout == .zen || layout == .newspaper
                            ? .clear
                            : (game.flowMultiplier > 1 ? .orange.opacity(0.55) : .black.opacity(0.18)),
                            radius: game.flowMultiplier > 1 ? 14 : 6)
                VStack(spacing: 0) {
                    ForEach(0..<game.size, id: \.self) { row in
                        HStack(spacing: 0) {
                            ForEach(0..<game.size, id: \.self) { col in
                                cellView(index: row * game.size + col, cellSize: cell)
                            }
                        }
                    }
                }
                .frame(width: side, height: side)
                .scaleEffect(game.size == 16 ? zoomScale : 1)
                if game.paused {
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(.ultraThinMaterial)
                        .frame(width: side, height: side)
                    VStack(spacing: 14) {
                        Image(systemName: "pause.circle.fill").font(.system(size: 52))
                        Text("Pause").font(.title.bold())
                        Button("Weiter spielen") { game.paused = false }
                            .buttonStyle(.borderedProminent)
                    }
                    .foregroundStyle(game.theme.text)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .clipped()
        .gesture(
            MagnificationGesture()
                .onChanged { value in
                    guard game.size == 16 else { return }
                    zoomScale = min(3, max(1, lastZoomScale * value))
                }
                .onEnded { _ in lastZoomScale = zoomScale }
        )
        .onTapGesture(count: 2) {
            if game.size == 16 { zoomScale = 1; lastZoomScale = 1 }
        }
    }

    private var lineColor: Color {
        layout == .newspaper ? Color(white: 0.10) : game.theme.text
    }

    private func isPeer(_ index: Int) -> Bool {
        guard let selected = game.selected, let puzzle = game.puzzle else { return false }
        return game.peerCells(of: selected, puzzle: puzzle).contains(index)
    }

    private func cellBackground(_ index: Int) -> Color {
        let theme = game.theme
        if index == game.selected { return theme.accent.opacity(0.45) }
        if let selected = game.selected, game.board[selected] != 0, game.board[index] == game.board[selected] {
            return theme.accent.opacity(0.28)
        }
        if isPeer(index) { return theme.accent.opacity(0.12) }
        if let puzzle = game.puzzle, puzzle.variant == .jigsaw {
            let palette: [Color] = [.blue, .green, .orange, .pink, .purple, .teal, .yellow, .mint, .indigo]
            return palette[puzzle.regions[index] % palette.count].opacity(0.16)
        }
        if let puzzle = game.puzzle, puzzle.variant == .sudokuX {
            let r = index / 9, c = index % 9
            if r == c || r + c == 8 { return theme.accent.opacity(0.10) }
        }
        if let puzzle = game.puzzle, puzzle.variant == .hyper {
            let r = index / 9, c = index % 9
            if [1, 2, 3, 5, 6, 7].contains(r) && [1, 2, 3, 5, 6, 7].contains(c)
                && !(r == 4 || c == 4) { return theme.accent.opacity(0.10) }
        }
        return Color.clear
    }

    @ViewBuilder
    private func cellView(index: Int, cellSize: CGFloat) -> some View {
        let puzzle = game.puzzle
        let value = index < game.board.count ? game.board[index] : 0
        let isGiven = puzzle?.givens[index] != 0
        let isWrong = value != 0 && puzzle != nil && value != puzzle!.solution[index]
        let (boxRows, boxCols) = SudokuEngine.boxDims(size: game.size)
        let row = index / game.size, col = index % game.size
        let cage = puzzle?.cages.first { $0.cells.contains(index) }
        let cageLabel = cage != nil && cage!.cells.min() == index ? cage!.sum : nil

        ZStack {
            Rectangle().fill(cellBackground(index))
            if cage != nil {
                RoundedRectangle(cornerRadius: 3)
                    .stroke(style: StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
                    .foregroundStyle(game.theme.text.opacity(0.55))
                    .padding(1.5)
            }
            if let cageLabel {
                Text("\(cageLabel)")
                    .font(.system(size: max(8, cellSize * 0.24), weight: .bold))
                    .foregroundStyle(game.theme.text.opacity(0.75))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(2)
            }
            if value != 0 {
                Text(SudokuEngine.label(value, size: game.size))
                    .font(.system(size: cellSize * 0.58,
                                  weight: isGiven ? .bold : (layout == .zen ? .regular : .semibold),
                                  design: layout == .newspaper ? .serif
                                        : (layout == .zen ? .default : .rounded)))
                    .foregroundStyle(isWrong ? .red
                                     : (layout == .newspaper
                                        ? (isGiven ? Color(white: 0.08) : Color(white: 0.38))  // Druck vs. Bleistift
                                        : (isGiven ? game.theme.given : game.theme.entry)))
                    .monospacedDigit()
            } else if index < game.notes.count && !game.notes[index].isEmpty {
                notesGrid(index: index, cellSize: cellSize)
            }
            if let puzzle {
                ForEach(puzzle.marks.filter { $0.a == index }, id: \.b) { mark in
                    markView(mark: mark, cellSize: cellSize)
                }
            }
        }
        .frame(width: cellSize, height: cellSize)
        .overlay(alignment: .top) {
            Rectangle().fill(lineColor.opacity(row % boxRows == 0 ? 0.85 : 0.18))
                .frame(height: lineWidth(major: row % boxRows == 0))
        }
        .overlay(alignment: .leading) {
            Rectangle().fill(lineColor.opacity(col % boxCols == 0 ? 0.85 : 0.18))
                .frame(width: lineWidth(major: col % boxCols == 0))
        }
        .contentShape(Rectangle())
        .onTapGesture { game.tapCell(index) }
        .accessibilityLabel("Zeile \(row + 1), Spalte \(col + 1)\(value == 0 ? ", leer" : ", Wert \(SudokuEngine.label(value, size: game.size))")")
    }

    private func notesGrid(index: Int, cellSize: CGFloat) -> some View {
        let cols = game.size == 16 ? 4 : 3
        return VStack(spacing: 0) {
            ForEach(0..<cols, id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(0..<cols, id: \.self) { c in
                        let digit = r * cols + c + 1
                        Text(digit <= game.size && game.notes[index].contains(digit)
                             ? SudokuEngine.label(digit, size: game.size) : " ")
                            .font(.system(size: cellSize * 0.24,
                                          design: layout == .newspaper ? .serif : .default))
                            .foregroundStyle(game.lockedDigit == digit ? game.theme.accent
                                             : (layout == .newspaper ? Color(white: 0.40)
                                                : game.theme.text.opacity(0.65)))
                            .frame(width: cellSize / CGFloat(cols), height: cellSize / CGFloat(cols))
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func markView(mark: Mark, cellSize: CGFloat) -> some View {
        let size = game.size
        let dr = mark.b / size - mark.a / size
        let dc = mark.b % size - mark.a % size
        let symbol = mark.kind == .consecutive ? "●" : (dc == 1 ? ">" : (dr == 1 ? "∨" : "<"))
        Text(symbol)
            .font(.system(size: cellSize * 0.34, weight: .bold))
            .foregroundStyle(game.theme.accent)
            .offset(x: CGFloat(dc) * cellSize / 2, y: CGFloat(dr) * cellSize / 2)
    }
}
