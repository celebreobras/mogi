#!/bin/bash
# Duplo clique no Finder (ou bash verificar.command): testes + compilação no simulador.
cd "$(dirname "$0")" && exec scripts/build.sh "${1:-all}"
