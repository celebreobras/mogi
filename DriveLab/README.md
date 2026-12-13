# Drive Lab · 0.2

App iOS pessoal para explorar, dentro das regras oficiais da Apple, o que um app comum consegue fazer no **CarPlay** de um Chevrolet Tracker 2026 (MyLink) com iPhone no iOS 27, e medir o que funciona de verdade.

> **Status:** o código foi reescrito e organizado, mas **ainda não foi compilado com o SDK da Apple**. O ambiente de nuvem usado é Linux e o GitHub Actions desta conta está bloqueado por uma pendência de cobrança (ver [INSTALLATION.md](INSTALLATION.md)). A pipeline está pronta para rodar assim que a conta for liberada.

## O que tem

| Módulo | No iPhone | Na central (CarPlay) |
|---|---|---|
| **Painel** | Relógio, data, saudação, clima com sensação/umidade/vento/mín-máx, conexão, rota de áudio, estacionamento e comandos | — |
| **Widgets** (5) | Prévias funcionais, aparência CarPlay simulada, cadastro de comandos HTTP | Clima no trajeto, Tempo na vaga, Comando, Painel rotativo e **Diagnóstico** (`systemSmall`) |
| **Live Activity** | Cronômetro de estacionamento na Tela Bloqueada e Dynamic Island | Aparece no Dashboard (iOS 26+, só exibição) |
| **Navegador** | WKWebView com pesquisa Google, favoritos, histórico, voltar/avançar, tela cheia, atalhos e mídia | Não existe caminho oficial |
| **Mídia** | AVPlayer, clipe local, streams HLS de teste da Apple, AirPlay, Reproduzindo | Áudio pelo carro; vídeo só em veículos com "video in car" e parados |
| **Laboratório** | iOS, modelo, conexão, rotas de áudio, cenas, atividade dos widgets, registro de eventos, roteiro de testes e relatório | — |
| **Painel web** (opcional) | [drivelab-painel.vercel.app](https://drivelab-painel.vercel.app) — Next.js na Vercel: configuração remota, ping, comandos autenticados e simulador dos widgets | — |

## Começo rápido

- **Instalar no iPhone:** [INSTALLATION.md](INSTALLATION.md) (caminho oficial pelo Mac, o que dá para fazer só pelo celular, renovação de 7 dias).
- **Testar no carro:** [COMPATIBILITY.md](COMPATIBILITY.md) e a aba Laboratório → Roteiro de testes.
- **Entender o código:** [ARCHITECTURE.md](ARCHITECTURE.md).
- **Por que cada decisão:** [RESEARCH.md](RESEARCH.md) (pesquisa com fontes) e [AUDIT.md](AUDIT.md) (auditoria da versão 0.1).
- **Próximos passos:** [ROADMAP.md](ROADMAP.md). **Histórico:** [CHANGELOG.md](CHANGELOG.md).
- **Novas sessões do Claude Code:** [CLAUDE.md](CLAUDE.md).

## Comandos

```bash
swift test                          # testes do núcleo (Mac ou Linux com Swift)
sudo scripts/linux-swift.sh         # idem, em Linux sem Swift (baixa a imagem oficial)
scripts/build.sh all                # testes + simulador + IPA sem assinatura (Mac)
scripts/install-device.sh           # compila, assina com seu Personal Team e instala no iPhone (Mac)
python3 scripts/generate_xcodeproj.py   # regenera o projeto Xcode
cd web && npm ci && npm test && npm run build   # painel web
```

## Limites que o app respeita

Sem APIs privadas, sem jailbreak, sem contornar bloqueios de movimento, DRM ou o fluxo de assinatura da Apple. O temporizador é manual e não substitui comprovante de estacionamento. Use widgets e mídia com o veículo parado.

Dados meteorológicos: [Open-Meteo](https://open-meteo.com/) · CC BY 4.0.
