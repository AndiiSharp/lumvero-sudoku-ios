import SwiftUI

struct ContentView: View {
    @EnvironmentObject var game: GameViewModel
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack { HomeView(tab: $tab) }
                .tabItem { Label("Spielen", systemImage: "play.circle.fill") }
                .tag(0)
            NavigationStack { CampaignView(tab: $tab) }
                .tabItem { Label("Kampagne", systemImage: "map.fill") }
                .tag(1)
            NavigationStack { StatsView() }
                .tabItem { Label("Statistik", systemImage: "chart.bar.fill") }
                .tag(2)
            NavigationStack { ProfileView() }
                .tabItem { Label("Profil", systemImage: "person.crop.circle.fill") }
                .tag(3)
        }
        .tint(game.theme.accent)
        .overlay {
            if game.isGenerating {
                ZStack {
                    Color.black.opacity(0.35).ignoresSafeArea()
                    VStack(spacing: 12) {
                        ProgressView().controlSize(.large)
                        Text("Rätsel wird generiert …").font(.headline)
                    }
                    .padding(24)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                }
            }
        }
    }
}

struct HomeView: View {
    @EnvironmentObject var game: GameViewModel
    @Binding var tab: Int
    @State private var showNewGame = false
    @State private var showAcademy = false
    @State private var showSettings = false
    @State private var showTools = false
    @State private var goGame = false
    @State private var showChangelog = false
    @State private var treasureMessage: String? = nil
    @AppStorage("lastSeenVersion") private var lastSeenVersion = ""

    private var theme: ThemePalette { game.theme }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                heroCard
                if game.treasureAvailable || treasureMessage != nil { treasureCard }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                          spacing: 12) {
                    tile(game.isSundayToday ? "Sonntags-Boss" : "Tägliche Challenge",
                         game.isSundayToday ? "+\(SundayBoss.bonusPoints) Bonus" : "Jeden Tag neu",
                         game.isSundayToday ? "crown.fill" : "calendar", .orange) {
                        game.dailyGame(); goGame = true
                    }
                    tile("Neues Spiel", "11 Varianten · 6 Stufen", "square.grid.3x3.fill", theme.accent) {
                        showNewGame = true
                    }
                    tile("Kampagne", "120 Level", "map.fill", .green) { tab = 1 }
                    tile("2 Spieler", "Pass & Play", "person.2.fill", .pink) {
                        game.twoPlayerGame(); goGame = true
                    }
                    tile("Akademie", "Techniken lernen", "graduationcap.fill", .purple) { showAcademy = true }
                    tile("Werkzeuge", "Import & Löser", "wrench.and.screwdriver.fill", .teal) { showTools = true }
                }
                statsStrip
                Button { showSettings = true } label: {
                    Label("Einstellungen & Designs", systemImage: "paintpalette.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .tint(theme.accent)
                Text(Content.tips[Calendar.current.component(.day, from: Date()) % Content.tips.count])
                    .font(.footnote).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }
            .padding()
        }
        .background(
            LinearGradient(colors: [theme.background.opacity(0.55), theme.background.opacity(0.15)],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea()
        )
        .navigationTitle("Lumvero Sudoku")
        .sheet(isPresented: $showNewGame) { NewGameView(onStart: { goGame = true }) }
        .navigationDestination(isPresented: $goGame) { GameView() }
        .sheet(isPresented: $showAcademy) { AcademyView() }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showTools) { ToolsView() }
        .sheet(isPresented: $showChangelog) {
            NavigationStack { ChangelogView() }
        }
        .onAppear {
            if lastSeenVersion != "6.1" && !ScreenshotMode.isActive {
                lastSeenVersion = "6.1"
                showChangelog = true
            }
        }
    }

    // MARK: 6.1 Startseite

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Level \(game.stats.level)")
                        .font(.caption.weight(.bold)).textCase(.uppercase)
                        .foregroundStyle(.white.opacity(0.8))
                    Text(game.stats.rankTitle)
                        .font(.title2.weight(.heavy)).foregroundStyle(.white)
                }
                Spacer()
                MiniGridBadge()
                    .frame(width: 54, height: 54)
            }
            ProgressView(value: Double(game.stats.xp % 500), total: 500)
                .tint(.white)
            Text("\(500 - game.stats.xp % 500) XP bis Level \(min(100, game.stats.level + 1))")
                .font(.caption).foregroundStyle(.white.opacity(0.85))
            if game.puzzle != nil {
                NavigationLink {
                    GameView()
                } label: {
                    heroButtonLabel("Weiterspielen",
                                    "\(game.puzzle!.variant.name) · \(game.puzzle!.difficulty.name) · \(Int(game.progress * 100)) %",
                                    "play.fill")
                }
                .accessibilityIdentifier("continue")
            }
            Button {
                game.quickPlay(); goGame = true
            } label: {
                heroButtonLabel(game.puzzle == nil ? "Jetzt spielen" : "Schnelles Spiel",
                                "Letzte Variante & Stufe", "bolt.fill")
            }
            .accessibilityIdentifier("quickplay")
        }
        .padding(18)
        .background(
            LinearGradient(colors: [theme.accent, theme.accent.opacity(0.65), Color.purple.opacity(0.75)],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .shadow(color: theme.accent.opacity(0.35), radius: 14, y: 6)
    }

    private func heroButtonLabel(_ title: String, _ subtitle: String, _ icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3.bold())
                .frame(width: 40, height: 40)
                .background(.white.opacity(0.25), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(subtitle).font(.caption).opacity(0.85).lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.subheadline.bold()).opacity(0.7)
        }
        .foregroundStyle(.white)
        .padding(12)
        .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var treasureCard: some View {
        Button {
            if game.treasureAvailable { treasureMessage = game.claimTreasure() }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "shippingbox.fill").font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.orange, in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text(game.treasureAvailable ? "Tägliche Schatztruhe" : "Schatztruhe geöffnet")
                        .font(.headline).foregroundStyle(.primary)
                    Text(treasureMessage ?? "Tippen zum Öffnen – jeden Tag eine Belohnung")
                        .font(.caption).foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
            }
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func tile(_ title: String, _ subtitle: String, _ icon: String, _ color: Color,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon)
                    .font(.title3.bold()).foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(color.gradient, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.weight(.bold)).foregroundStyle(.primary)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(title)
    }

    private var statsStrip: some View {
        HStack(spacing: 0) {
            statCell("\(game.stats.currentStreak)", "Serie", "flame.fill", .orange)
            Divider().frame(height: 34)
            statCell("\(game.stats.won)", "Gelöst", "checkmark.seal.fill", .green)
            Divider().frame(height: 34)
            statCell("\(game.stats.points)", "Punkte", "star.fill", .yellow)
        }
        .padding(.vertical, 12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func statCell(_ value: String, _ label: String, _ icon: String, _ color: Color) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: icon).foregroundStyle(color).font(.caption)
                Text(value).font(.headline.monospacedDigit())
            }
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Leichtes Eindrücken beim Tippen.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Kleines 3×3-Logo für die Startseite.
struct MiniGridBadge: View {
    var body: some View {
        VStack(spacing: 3) {
            ForEach(0..<3, id: \.self) { r in
                HStack(spacing: 3) {
                    ForEach(0..<3, id: \.self) { c in
                        let n = [[5, 0, 1], [0, 9, 0], [3, 0, 7]][r][c]
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(.white.opacity(n == 0 ? 0.2 : 0.9))
                            .overlay(Text(n == 0 ? "" : "\(n)")
                                .font(.system(size: 10, weight: .heavy, design: .rounded))
                                .foregroundStyle(.purple))
                    }
                }
            }
        }
    }
}

struct NewGameView: View {
    var onStart: () -> Void = {}
    @EnvironmentObject var game: GameViewModel
    @Environment(\.dismiss) var dismiss
    @State private var variant: SudokuVariant = .classic
    @State private var difficulty: Difficulty = .medium
    @State private var mode: GameMode = .classic

    var body: some View {
        NavigationStack {
            Form {
                Section("Modus") {
                    ForEach(GameMode.allCases) { m in
                        Button {
                            mode = m
                        } label: {
                            HStack {
                                Circle().fill(m.color).frame(width: 12, height: 12)
                                VStack(alignment: .leading) {
                                    Text(m.name).foregroundStyle(.primary)
                                    Text(m.detail).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if mode == m { Image(systemName: "checkmark") }
                            }
                        }
                    }
                }
                Section("Schwierigkeit") {
                    Picker("Schwierigkeit", selection: $difficulty) {
                        ForEach(Difficulty.allCases) { d in Text(d.name).tag(d) }
                    }
                    .pickerStyle(.segmented)
                }
                Section("Variante") {
                    ForEach(SudokuVariant.allCases) { v in
                        Button {
                            variant = v
                        } label: {
                            HStack(spacing: 12) {
                                VariantPreview(variant: v).frame(width: 52, height: 52)
                                VStack(alignment: .leading) {
                                    Text(v.name).foregroundStyle(.primary)
                                    Text(v.rule).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if variant == v { Image(systemName: "checkmark") }
                            }
                        }
                    }
                }
                Button {
                    game.newGame(variant: variant, difficulty: difficulty, mode: mode)
                    dismiss()
                    onStart()
                } label: {
                    Label("Spiel starten", systemImage: "play.fill")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.borderedProminent)
            }
            .navigationTitle("Neues Spiel")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
            }
        }
    }
}
