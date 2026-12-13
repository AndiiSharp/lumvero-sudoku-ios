#!/usr/bin/env bash
# Erzeugt App-Store-Screenshots im Simulator: iPhone (6,9") und iPad (13").
# Aufruf: ci/screenshots.sh <iphone-udid>
set -uo pipefail
IPHONE="$1"
APP=$(ls -d build/dd/Build/Products/Debug-iphonesimulator/SudokuMaster.app 2>/dev/null | head -1)
[ -n "$APP" ] || { echo "kein App-Build gefunden"; exit 0; }
BID=de.lumero.sudoku
SCENES="home game killer notes zen"
mkdir -p out/iphone out/ipad

IPAD=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
d=json.load(sys.stdin)['devices']
rts=sorted(r for r in d if 'iOS' in r)
for r in reversed(rts):
  for x in d[r]:
    if x['name'].startswith('iPad Pro 13'): print(x['udid']); sys.exit()
")

shoot() {
  local DEV="$1" DIR="$2"
  xcrun simctl boot "$DEV" 2>/dev/null || true
  xcrun simctl bootstatus "$DEV" -b >/dev/null 2>&1 || true
  xcrun simctl status_bar "$DEV" override --time "9:41" --dataNetwork wifi --wifiMode active \
    --wifiBars 3 --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100 || true
  xcrun simctl ui "$DEV" appearance dark || true
  xcrun simctl install "$DEV" "$APP"
  for S in $SCENES; do
    xcrun simctl terminate "$DEV" "$BID" 2>/dev/null || true
    xcrun simctl launch "$DEV" "$BID" -shot "$S" || echo "launch fehlgeschlagen $S"
    sleep 9
    xcrun simctl io "$DEV" screenshot "$DIR/$S.png" >/dev/null 2>&1 && echo "OK $DIR/$S.png"
  done
  xcrun simctl shutdown "$DEV" || true
}

shoot "$IPHONE" out/iphone
[ -n "$IPAD" ] && shoot "$IPAD" out/ipad || echo "kein iPad-Simulator"
ls -la out/iphone out/ipad
