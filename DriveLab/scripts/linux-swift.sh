#!/bin/bash
# Roda os testes do núcleo (Sources/Core) num Linux sem Swift instalado, como a nuvem
# do Claude Code. Baixa a imagem oficial swift:6.2-noble do Docker Hub (sem Docker),
# extrai num diretório e executa `swift test` via chroot. Precisa de root.
#
# Uso: scripts/linux-swift.sh [diretório-da-imagem]   (padrão: /tmp/drivelab-swift)
#      scripts/linux-swift.sh /tmp/drivelab-swift build -Xswiftc -swift-version -Xswiftc 6
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="${1:-/tmp/drivelab-swift}"; shift || true
ARGS=("${@:-test}")

if [ ! -x "$ROOT/usr/bin/swift" ]; then
  echo "▸ Baixando swift:6.2-noble (≈1 GB; o Docker Hub às vezes responde 429, o script repete)"
  python3 -I scripts/pull_image.py library/swift 6.2-noble "$ROOT"
fi

mountpoint -q "$ROOT/proc" || mount -t proc proc "$ROOT/proc"
mountpoint -q "$ROOT/dev" || mount --bind /dev "$ROOT/dev"
rm -rf "$ROOT/work" && mkdir -p "$ROOT/work"
tar --exclude=./web --exclude=./.build --exclude=./build -cf - . | tar -xf - -C "$ROOT/work"
chroot "$ROOT" /bin/bash -c "cd /work && HOME=/root swift ${ARGS[*]}"
