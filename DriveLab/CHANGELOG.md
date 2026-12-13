# Changelog

Formato: [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/). Versões seguem `MARKETING_VERSION` em `Config/Base.xcconfig`.

## [0.2.0] — 2026-12-13

Reconstrução completa a partir da 0.1. A versão original está na branch `claude/drivelab-v0.1-original`; a auditoria está em [AUDIT.md](AUDIT.md).

### Adicionado
- **App com 5 abas**: Painel, Widgets, Navegador, Mídia e Laboratório, com visual claro, azul profundo e azul elétrico, e Liquid Glass moderado.
- **5 widgets** `systemSmall`: Clima no trajeto, Tempo na vaga, Comando, Painel rotativo e Diagnóstico.
- **Live Activity** de estacionamento (Tela Bloqueada, Dynamic Island e CarPlay).
- **Comandos HTTP** configuráveis (ação ou liga/desliga), com token no Keychain.
- **Navegador** com barra de endereço, busca Google, favoritos, histórico, tela cheia e mídia inline.
- **Laboratório de mídia**: clipe local, áudio, HLS de teste da Apple, AirPlay e Reproduzindo.
- **Laboratório**: sistema, conexão, rotas de áudio, cenas, atividade dos widgets, registro de eventos, roteiro de testes no carro com relatório exportável e ajustes.
- **Config remota** (`/api/config`) e **painel web** Next.js com simulador de widgets e endpoints autenticados.
- **Gerador de projeto Xcode** determinístico e pastas sincronizadas.
- **Testes** do núcleo (SwiftPM/XCTest), scripts de build e instalação, workflow do GitHub Actions.
- Documentação: README, CLAUDE, ARCHITECTURE, ROADMAP, COMPATIBILITY, INSTALLATION, RESEARCH, AUDIT.
- Ícone novo.

### Corrigido
- App e widgets não compartilhavam dados (faltava App Group).
- `WKWebView` recriada a cada redesenho.
- Propriedades estáticas mutáveis nos intents (erro em Swift 6).
- Script de verificação podia esconder falha do `xcodebuild`.

### Verificado nesta versão
- Núcleo: 18 testes no Linux (Swift 6.2.4), 17 passaram e 1 foi pulado (exige internet). Compila sem avisos, inclusive no modo Swift 6.
- Sintaxe dos 25 arquivos Swift: sem erros (`swiftc -parse`).
- Projeto Xcode, plists, esquema e workflow: estrutura validada por parsers.
- Painel web: 7 testes, checagem de tipos e build de produção passaram; rotas exercitadas localmente.

### Ainda não verificado
- Compilação do app e dos widgets com o SDK da Apple (GitHub Actions bloqueado por cobrança).
- Instalação no iPhone e testes no CarPlay.

## [0.1.0] — recebida
Versão inicial gerada pelo ChatGPT: app com 2 abas e 2 widgets.
