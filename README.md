# Lumvero Sudoku – iOS (Version 6.0, Build 2)

Vollständiges Xcode-Projekt der iOS-Version von Lumvero Sudoku (SwiftUI, iOS 17+, iPhone + iPad),
als Schwester-App zur Android-Version 6.0. Komplett offline, werbefrei, kein Tracking, keine Berechtigungen.

## Ehrlich vorweg
Dieses Paket wurde auf Linux erstellt – ohne macOS/Xcode und ohne Apple-Developer-Zertifikat.
Eine signierte IPA oder ein direkter App-Store-Upload ist damit technisch nicht möglich und wird
auch nicht vorgetäuscht. Die reine Engine-Logik (inkl. Backup-Codec und Coach-Techniken) ist per
`swift test` echt getestet; der SwiftUI-Code ist parse-geprüft und konservativ mit bekannten
iOS-17-APIs geschrieben, aber erst der erste Xcode-/CI-Build auf einem Mac bestätigt ihn vollständig.
Auf einem Mac musst du nur noch dein Team auswählen und archivieren (siehe `app-store/checkliste-upload.md`).

## Neu in 6.0
- **Layout-Studio** (Einstellungen, persistiert): Modern Flagship, Ultra-Minimalist Zen
  (maximales Brett, dünne Linien, reduzierte Controls), Pro-Speedrunner Cockpit (Werkzeuge im
  Daumenbereich unter dem Ziffernblock, inkl. Auto-Kandidaten und Killer-Kombinationen),
  Classic Newspaper (Papier, Serifenschrift, Bleistift-Look).
- **Ziffernblock-Layouts**: 1 Reihe, 2 Reihen kompakt, 3×3 klassisch (persistiert).
- **Smart-Assist-Stufen**: Purist / Ausgewogen / Komfort-Flow steuern wirksam
  Auto-Notiz-Bereinigung, Auto-Fehler-Löschen nach 1 Sekunde (Komfort), Auto-Fokus und Ziffern-Lock.
- **Coach 2.0**: Akademie-Lektionen für Naked/Hidden Single, Pairs, Triples, Pointing, Box/Line,
  X-Wing, Y-Wing, Swordfish und XY-Chain (mit Diagrammen). Die Hinweis-Erkennung beherrscht jetzt
  zusätzlich Naked/Hidden Triple, Pointing Pair/Triple, Box/Line, X-Wing, Y-Wing und Swordfish –
  per Sicherheitstests geprüft (keine Eliminierung entfernt je den Lösungskandidaten).
  XY-Chain ist ehrlich nur Lektion, keine automatische Erkennung.
- **Parität**: Punkte-Shop (Hinweis-Gutscheine, Fehler-Schutzschild, XP-Boost, Aurora-Design),
  tägliche Schatztruhe, 2-Spieler Pass-&-Play (richtig +10 / falsch −5, abwechselnde Züge),
  Flow-Kombo, Double-/Triple-Clear-Bonus, Sonntags-Boss (+200 Punkte, rotierende Variante),
  Mega-16×16-Pinch-Zoom, „Neu in 6.0“-Changelog in der App.
- **Cross-Platform-JSON-Backup (Format v6)**: Export per Teilen-Blatt/Text und Import per
  Textfeld oder Datei unter Einstellungen → Backup. Identisches Format wie Android
  (siehe unten), Beispiel: `backup-v6-sample.json` (platform "android").

Erhalten bleiben: alle 11 Varianten, 6 Schwierigkeitsgrade, Modi, Daily, 120-Level-Kampagne,
Erfolge, XP/Level 1–100, 10 Themes (+ Aurora als Shop-Theme), Sounds/Musik, deutsche UI.
Spielstände und Statistiken aus 5.0 werden übernommen (neue Felder sind optional/abwärtskompatibel).

## Backup-Format v6 (Android = iOS)
```json
{
 "schema":"sudoku-master-backup",
 "schemaVersion":6,
 "appVersion":"6.0",
 "platform":"ios",
 "exportedAt":"<ISO8601 UTC>",
 "profile":{"points":0,"xp":0,"level":1},
 "statistics":{"<key>":0},
 "achievements":["<id>"],
 "settings":{"<key>":"<string>"},
 "currentGame": null
}
```
`currentGame` ist `null` oder ein Objekt mit `variant`, `difficulty`, `puzzle`, `solution`,
`values` (Zeichenketten, `0` = leer, Mega zusätzlich `A`–`G` für 10–16), `notes`
(kommagetrennt pro Zelle, Kandidaten-Zeichen aneinandergereiht, leer = keine Notizen),
`elapsedSeconds`, `mistakes`, `hintsUsed`. Schwierigkeits-IDs:
`beginner/easy/medium/hard/expert/grandmaster` (Import akzeptiert auch `"0"`–`"5"`).
Varianten-IDs: `classic, sudokuX, killer, hyper, jigsaw, antiKnight, antiKing, consecutive,
greaterThan, mini6, mega16`. Hinweis: Käfige/Jigsaw-Regionen/Markierungen stehen nicht im
Format; solche Spiele werden beim Import ehrlich als Klassisch übernommen (wenn die Lösung
klassisch gültig ist) oder übersprungen – die App meldet das.

## Enthalten
- `SudokuMaster.xcodeproj` – App- + Unit-Test-Target, Bundle-ID `com.andrej.sudokumaster`, Version 6.0 (Build 2)
- `SudokuMaster/` – SwiftUI-App (Startscreen, Bottom-Navigation Spielen/Kampagne/Statistik/Profil,
  Spielbrett mit Highlights, Notizen, Fehler-Markierung, Pause, Ziffernblock mit Restzählern,
  Werkzeuge, Zahl-Lock, Flow-Kombo, Layout-Studio, Shop, Schatztruhe, 2-Spieler, Backup)
- `SudokuMaster/Engine/` – reine Swift-Engine (nur Foundation): `SudokuEngine.swift`
  (Generator/Solver mit Eindeutigkeitsgarantie für alle 11 Varianten, Coach-Hinweise,
  Killer-Kombinationen), `V6Logic.swift` (Layout/Assist/Shop/Truhe/Boss/Wertung),
  `BackupCodec.swift` (Backup-Format v6)
- `SudokuMasterTests/` – XCTest-Tests (Varianten gültig & eindeutig, Hinweis-Sicherheit,
  Backup-Roundtrip + Android-Sample-Import, Shop-/Truhen-/Wertungs-Logik)
- `Package.swift` – Engine-Tests ohne Xcode ausführen: `swift test` (z. B. auf Linux/macOS)
- `backup-v6-sample.json` – Beispiel-Backup mit `"platform":"android"` zum Import-Testen
- `SudokuMaster/Assets.xcassets` – App-Icon (1024×1024) + AccentColor
- `SudokuMaster/PrivacyInfo.xcprivacy` – keine Datensammlung, UserDefaults-Grund CA92.1
- `ExportOptions.plist` – App-Store-Export (Team-ID als Platzhalter markiert)
- `.github/workflows/ios.yml` – CI auf macOS-Runnern (Build/Test ohne Signing, optional Archive mit Secrets)
- `app-store/` – Metadaten (DE/EN), Datenschutz, Review-Notes, Screenshot-Mockups, Upload-Checkliste

## Bauen, Testen, aufs Gerät bringen
1. **Engine-Tests ohne Mac**: `swift test` im Projektordner (Swift-Toolchain genügt).
2. **App bauen (Mac)**: `SudokuMaster.xcodeproj` in Xcode öffnen, Team auswählen, Run/Archive.
3. **Ohne Mac (GitHub Actions)**: Repo pushen – der Workflow baut und testet auf macOS-Runnern
   ohne Signing; Archive/IPA nur mit den im Workflow dokumentierten Secrets.
4. **TestFlight/App Store**: braucht das Apple Developer Program (99 USD/Jahr) plus
   Zertifikat/Profil als Secrets bzw. Xcode-Signing (siehe `app-store/checkliste-upload.md`).
5. **Sideload ohne Developer-Account**: Mit einer kostenlosen Apple-ID kannst du die App per
   Xcode direkt auf dein eigenes iPhone installieren („Personal Team“); die Signatur läuft dann
   nach 7 Tagen ab und muss per erneutem Run aus Xcode erneuert werden. Alternativ können
   Sideload-Tools (z. B. AltStore/SideStore) eine selbst gebaute IPA mit deiner Apple-ID signieren –
   ebenfalls mit 7-Tage-Ablauf und App-Limits der kostenlosen Mitgliedschaft. Eine fertige
   signierte IPA liegt diesem Paket nicht bei und kann ohne dein Zertifikat nicht entstehen.

## Bekannte Unterschiede zur Android-Version 6.0
- Eigenständige SwiftUI-Neuimplementierung des Spielgefühls, kein 1:1-Port aller Android-Features
  (z. B. kein Radialmenü/QR-Code auf iOS).
- Spielstände synchronisieren nicht automatisch; der Austausch läuft über das v6-JSON-Backup
  (Export/Import manuell, Format identisch).
- Sounds/Musik stammen aus den Android-Assets (OGG → M4A), Theme-Bilder als JPG übernommen.


## Build & Release

GitHub Actions (`.github/workflows/ios.yml`) baut, testet und erzeugt Screenshots bei jedem Push auf `main`. Upload zu App Store Connect: Workflow manuell mit `upload=true` starten (Secrets `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`).
