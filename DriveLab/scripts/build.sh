#!/bin/bash
# Compila o Drive Lab. Funciona no Mac local e no GitHub Actions.
#
#   scripts/build.sh test     testes do núcleo (swift test)
#   scripts/build.sh sim      app + widgets para o simulador, sem assinatura
#   scripts/build.sh device   app + widgets para iPhone, sem assinatura (só compila)
#   scripts/build.sh ipa      gera build/DriveLab-unsigned.ipa (ver INSTALLATION.md)
#   scripts/build.sh all      test + sim + ipa
set -euo pipefail
cd "$(dirname "$0")/.."

MODE="${1:-all}"
DD="${DERIVED_DATA:-build/DerivedData}"
mkdir -p build

xcb() {
  # Com pipefail, uma falha do xcodebuild interrompe o script. O filtro nunca falha.
  if command -v xcbeautify >/dev/null; then
    xcodebuild "$@" 2>&1 | tee -a build/xcodebuild.log | xcbeautify --quieter
  else
    xcodebuild "$@" 2>&1 | tee -a build/xcodebuild.log | { grep -E "error:|BUILD|\*\*" || true; }
  fi
}

run_test() {
  echo "▸ Testes do núcleo"
  swift test 2>&1 | tee build/swift-test.log
}

run_sim() {
  echo "▸ Compilação para simulador"
  python3 scripts/generate_xcodeproj.py
  xcb -project DriveLab.xcodeproj -scheme DriveLab -configuration Debug \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "$DD" \
    CODE_SIGNING_ALLOWED=NO build
  local app="$DD/Build/Products/Debug-iphonesimulator/DriveLab.app"
  test -f "$app/PlugIns/DriveWidgets.appex/DriveWidgets" || { echo "Extensão ausente no app"; exit 1; }
  test -s "$app/Signal.mp4" || { echo "Clipe ausente no app"; exit 1; }
  echo "OK • app, extensão e mídia presentes (simulador)"
}

run_device() {
  echo "▸ Compilação para iPhone (sem assinatura)"
  python3 scripts/generate_xcodeproj.py
  xcb -project DriveLab.xcodeproj -scheme DriveLab -configuration Release \
    -destination 'generic/platform=iOS' -derivedDataPath "$DD" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build
}

run_ipa() {
  run_device
  local app="$DD/Build/Products/Release-iphoneos/DriveLab.app"
  local lab_id
  lab_id="$(xcodebuild -project DriveLab.xcodeproj -target DriveLab -configuration Release -showBuildSettings 2>/dev/null \
            | awk -F' = ' '/^ *LAB_ID = /{print $2; exit}')"
  echo "▸ Assinatura ad hoc com entitlements (LAB_ID=$lab_id)"
  # Assinatura "-" não instala sozinha: só registra os entitlements (App Group)
  # para que o reassinador (Xcode, SideStore etc.) os preserve.
  local ent="build/entitlements.plist"
  sed "s/\$(LAB_ID)/$lab_id/g" Config/DriveLab.entitlements > "$ent"
  codesign --force --sign - --entitlements "$ent" "$app/PlugIns/DriveWidgets.appex"
  codesign --force --sign - --entitlements "$ent" "$app"
  rm -rf build/Payload build/DriveLab-unsigned.ipa
  mkdir -p build/Payload
  cp -R "$app" build/Payload/
  (cd build && zip -qry DriveLab-unsigned.ipa Payload)
  rm -rf build/Payload
  echo "OK • build/DriveLab-unsigned.ipa ($(du -h build/DriveLab-unsigned.ipa | cut -f1))"
}

case "$MODE" in
  test) run_test ;;
  sim) run_sim ;;
  device) run_device ;;
  ipa) run_ipa ;;
  all) run_test; run_sim; run_ipa ;;
  *) echo "Uso: $0 [test|sim|device|ipa|all]"; exit 2 ;;
esac
