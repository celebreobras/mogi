#!/bin/bash
# Mac → iPhone, pelo caminho oficial: assinatura automática com o seu Personal Team
# e instalação via devicectl. Pensado para rodar pelo Claude Code Remote Control.
#
# Pré-requisitos (uma vez, no Mac):
#   1. Xcode → Settings → Accounts: sua Conta Apple adicionada.
#   2. iPhone pareado com o Mac (cabo ou, no iOS 27, Wi-Fi na mesma rede).
#   3. Config/Local.xcconfig com DEVELOPMENT_TEAM (ver Local.xcconfig.example).
#
# Uso: scripts/install-device.sh            (primeiro iPhone conectado)
#      DEVICE_ID=<uuid> scripts/install-device.sh
set -euo pipefail
cd "$(dirname "$0")/.."

python3 scripts/generate_xcodeproj.py
DD="build/DeviceDerivedData"
mkdir -p build

echo "▸ Compilando e assinando (Personal Team, assinatura automática)"
if ! xcodebuild -project DriveLab.xcodeproj -scheme DriveLab -configuration Debug \
  -destination 'generic/platform=iOS' -derivedDataPath "$DD" \
  -allowProvisioningUpdates build 2>&1 | tee build/install.log | { grep -E "error:|Signing|BUILD" || true; }; then
  echo "Falha na compilação/assinatura (log em build/install.log). Veja INSTALLATION.md › Problemas comuns."
  exit 1
fi

APP="$DD/Build/Products/Debug-iphoneos/DriveLab.app"
BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")"

if [ -z "${DEVICE_ID:-}" ]; then
  xcrun devicectl list devices --json-output build/devices.json >/dev/null
  DEVICE_ID="$(python3 - <<'PY'
import json
data = json.load(open("build/devices.json"))
for d in data.get("result", {}).get("devices", []):
    hw = d.get("hardwareProperties", {})
    cp = d.get("connectionProperties", {})
    if hw.get("platform") == "iOS" and cp.get("pairingState") == "paired":
        print(d["identifier"]); break
PY
)"
fi
if [ -z "$DEVICE_ID" ]; then
  echo "Nenhum iPhone pareado encontrado. Dispositivos vistos:"
  xcrun devicectl list devices
  exit 1
fi

echo "▸ Instalando $BUNDLE_ID em $DEVICE_ID"
xcrun devicectl device install app --device "$DEVICE_ID" "$APP"
xcrun devicectl device process launch --device "$DEVICE_ID" "$BUNDLE_ID" || \
  echo "Instalado. Se o iOS pedir, confie no desenvolvedor em Ajustes → Geral → VPN e Gerenciamento de Dispositivo."
echo "OK • instalado. O perfil gratuito vale 7 dias: rode este script de novo para renovar."
