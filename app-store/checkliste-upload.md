# Checkliste: Von diesem Paket in den App Store

## Was du brauchst
1. **Apple Developer Program** – Mitgliedschaft für 99 USD/Jahr: https://developer.apple.com/programs/
2. **Einen Mac mit Xcode** (kostenlos im Mac App Store) ODER ein GitHub-Repo mit dem mitgelieferten CI-Workflow (`.github/workflows/ios.yml`, läuft auf macOS-Runnern).
3. Eine öffentlich erreichbare **Datenschutz-URL** (datenschutz.md z. B. per GitHub Pages hosten) und eine Support-URL.

## Schritt für Schritt (mit Mac)
1. ZIP entpacken, `SudokuMaster.xcodeproj` in Xcode öffnen.
2. Links das Projekt „SudokuMaster“ wählen → Target „SudokuMaster“ → Reiter „Signing & Capabilities“.
3. Häkchen bei „Automatically manage signing“, bei **Team** dein Apple-Developer-Team auswählen.
   Bundle-ID bleibt `com.andrej.sudokumaster` (falls vergeben: eigene ID wählen und in App Store Connect dieselbe verwenden).
4. Oben als Ziel „Any iOS Device (arm64)“ wählen.
5. Menü **Product → Archive**. Xcode baut und signiert die App.
6. Im Organizer-Fenster: **Distribute App → App Store Connect → Upload**.
7. In **App Store Connect** (https://appstoreconnect.apple.com) unter „Meine Apps“ → „+“ eine neue App anlegen:
   Name „Sudoku Master“, Bundle-ID wie oben, SKU frei wählbar (z. B. sudoku-master-001).
8. Metadaten aus `metadaten-de.md` übernehmen, Screenshots hochladen (echte Simulator-Screenshots empfohlen, siehe screenshot-plan.md),
   Altersfreigabe-Fragebogen ausfüllen (alles „Nein“ → 4+), Datenschutz-Angaben: „Keine Daten erfasst“.
9. Den hochgeladenen Build auswählen, Review-Notes aus `review-notes.md` einfügen, „Zur Prüfung einreichen“.
10. Optional vorher per **TestFlight** selbst testen: Build in App Store Connect unter TestFlight freigeben und dich als internen Tester einladen.

## Ohne eigenen Mac (GitHub Actions)
1. Projekt in ein GitHub-Repo pushen – der Workflow baut und testet automatisch auf einem macOS-Runner (ohne Signing).
2. Für Archive/IPA die im Workflow dokumentierten Secrets hinterlegen (Zertifikat, Provisioning Profile, Team-ID) und den Workflow manuell starten.
3. Die erzeugte IPA liegt als Artefakt bereit und kann per Transporter-App oder API-Key hochgeladen werden.

## TestFlight & Sideload ohne Developer-Account
- **TestFlight** setzt das Apple Developer Program (99 USD/Jahr) voraus: Build per Xcode oder
  GitHub-Actions-Archive (Secrets) hochladen, dann in App Store Connect unter TestFlight freigeben.
- **Ohne Developer-Account (kostenlose Apple-ID):** In Xcode mit „Personal Team“ direkt auf das
  eigene iPhone installieren. Die Signatur läuft nach 7 Tagen ab (erneut aus Xcode starten).
  Alternativ eine selbst gebaute IPA per Sideload-Tool (z. B. AltStore/SideStore) mit der eigenen
  Apple-ID signieren – ebenfalls 7-Tage-Ablauf. Kein App-Store-/TestFlight-Vertrieb möglich.
- Aktuelle Version dieses Pakets: **6.0 (Build 2)**.

## Wichtig
- Eine signierte IPA kann nur mit deinem Apple-Zertifikat entstehen – sie ist bewusst nicht Teil dieses Pakets.
- Versionsnummer bei jedem neuen Upload erhöhen (MARKETING_VERSION / CURRENT_PROJECT_VERSION im Xcode-Projekt).
