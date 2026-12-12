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

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 4) {
                    Text("Lumvero Sudoku").font(.largeTitle.bold())
                    Text("Version 6.0 · Layout-Studio & Coach 2.0").font(.subheadline).foregroundStyle(.secondary)
                    Label("Streak: \(game.stats.currentStreak) · Punkte: \(game.stats.points)",
                          systemImage: "flame.fill")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.orange)
                }
                if game.puzzle != nil {
                    NavigationLink {
                        GameView()
                    } label: {
                        Label("Weiterspielen", systemImage: "play.fill")
                            .font(.title3.bold())
                            .frame(maxWidth: .infinity, minHeight: 60)
                    }
                    .buttonStyle(.borderedProminent)
                }
                Button {
                    game.quickPlay(); goGame = true
                } label: {
                    Label("Quick-Play", systemImage: "bolt.fill")
                        .font(.title3.bold()).frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(.bordered)
                Button {
                    showNewGame = true
                } label: {
                    Label("Neues Spiel", systemImage: "plus.circle.fill")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(.bordered)
                Button {
                    game.dailyGame(); goGame = true
                } label: {
                    Label(game.isSundayToday ? "Sonntags-Boss (+\(SundayBoss.bonusPoints) Bonus)"
                                             : "Tägliche Challenge",
                          systemImage: game.isSundayToday ? "crown.fill" : "calendar")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(.bordered)
                Button {
                    game.twoPlayerGame(); goGame = true
                } label: {
                    Label("2 Spieler (Pass-&-Play)", systemImage: "person.2.fill")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(.bordered)
                if game.treasureAvailable {
                    Button {
                        treasureMessage = game.claimTreasure()
                    } label: {
                        Label("Tägliche Schatztruhe öffnen", systemImage: "shippingbox.fill")
                            .font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
                }
                if let treasureMessage {
                    Text(treasureMessage)
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.orange)
                        .multilineTextAlignment(.center)
                }
                HStack(spacing: 12) {
                    Button { showAcademy = true } label: {
                        Label("Akademie", systemImage: "graduationcap.fill")
                            .frame(maxWidth: .infinity, minHeight: 48)
                    }.buttonStyle(.bordered)
                    Button { showTools = true } label: {
                        Label("Werkzeuge", systemImage: "wrench.and.screwdriver.fill")
                            .frame(maxWidth: .infinity, minHeight: 48)
                    }.buttonStyle(.bordered)
                    Button { showSettings = true } label: {
                        Label("Einstellungen", systemImage: "gearshape.fill")
                            .frame(maxWidth: .infinity, minHeight: 48)
                    }.buttonStyle(.bordered)
                }
                if game.puzzle != nil {
                    NavigationLink("Zum aktuellen Spiel") { GameView() }
                        .font(.subheadline)
                }
                Text(Content.tips[Calendar.current.component(.day, from: Date()) % Content.tips.count])
                    .font(.footnote).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
        }
        .background(game.theme.background.opacity(0.35))
        .navigationTitle("Spielen")
        .sheet(isPresented: $showNewGame) { NewGameView(onStart: { goGame = true }) }
        .navigationDestination(isPresented: $goGame) { GameView() }
        .sheet(isPresented: $showAcademy) { AcademyView() }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showTools) { ToolsView() }
        .sheet(isPresented: $showChangelog) {
            NavigationStack { ChangelogView() }
        }
        .onAppear {
            if lastSeenVersion != "6.0" {
                lastSeenVersion = "6.0"
                showChangelog = true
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
