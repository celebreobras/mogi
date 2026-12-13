# Drive Lab · contexto permanente para o Claude Code

Leia isto antes de alterar qualquer arquivo. Mantenha este arquivo atualizado ao mudar decisões.

## Quem e para quê
- Projeto pessoal do usuário (não publicar na App Store). iPhone com iOS 27, Chevrolet Tracker 2026 com MyLink e CarPlay sem fio.
- O usuário entende lógica, mas não programa no dia a dia: explique de forma didática, em português do Brasil.
- Normalmente trabalha **só pelo celular**. Conta Apple **gratuita** (Personal Team). GitHub Free (repositório público `celebreobras/mogi`, pasta `DriveLab/`). Vercel disponível. Mac com Xcode existe, mas fica em casa.

## Regras do projeto
- Somente APIs públicas. Nada de jailbreak, entitlements privados, contorno de restrição de movimento, DRM ou assinatura.
- Nunca afirmar que compilou sem compilar. SwiftUI/WidgetKit só compilam no macOS (GitHub Actions ou Mac via Remote Control). No Linux, só `swift test` do núcleo.
- Nunca colocar tokens em código, JSON público, logs ou commits. Tokens ficam no Keychain (app) ou nas variáveis da Vercel.
- Interface 100% em português do Brasil. Visual: fundo claro, azul profundo `#0B2350`, azul elétrico `#2F7BFF`, SF Pro, SF Symbols, Liquid Glass com moderação (ver `Sources/SharedUI/Theme.swift`).

## Estrutura
```
DriveLab/
  DriveLab.xcodeproj      gerado por scripts/generate_xcodeproj.py (NÃO editar à mão)
  Config/                 Base.xcconfig (LAB_ID, time), Info.plists, entitlements (App Group)
  Sources/Core/           Swift puro + Foundation. Compilado no app, na extensão e no pacote SwiftPM (testes)
  Sources/SharedUI/       SwiftUI comum: tema, telas dos widgets, Live Activity
  Sources/Intents/        App Intents dos botões dos widgets (app + extensão)
  Sources/App/            app (abas Painel, Widgets, Navegador, Mídia, Laboratório) + recursos
  Sources/Widgets/        extensão WidgetKit (5 widgets + Live Activity)
  Tests/DriveCoreTests/   XCTest do núcleo
  web/                    painel Next.js opcional (Vercel)
  scripts/                build.sh, install-device.sh, generate_xcodeproj.py, make_icon.py
```
- Pastas sincronizadas: um `.swift` novo em `Sources/<Pasta>` entra sozinho nos alvos definidos em `FOLDERS` do gerador. Só rode o gerador ao mudar alvos, pastas ou build settings, e faça commit do resultado (o CI confere).
- Código em `Sources/Core` não pode importar SwiftUI/UIKit e deve compilar no Linux (`#if canImport(FoundationNetworking)`).
- A extensão tem `APPLICATION_EXTENSION_API_ONLY` e a condição `WIDGET_EXTENSION`. Não use `UIApplication.shared` em Core/SharedUI/Intents.

## Decisões vigentes
- **App Group** `group.$(LAB_ID)` liga app e widgets (permitido na conta gratuita). `SharedStore` detecta se está ativo e cai para armazenamento isolado se não estiver.
- Widgets só `systemSmall` (única família do CarPlay). Toque fora de botões não abre o app no CarPlay sem entitlement CarPlay: não prometa isso.
- `ToggleParkingIntent` é `LiveActivityIntent` (roda no processo do app para iniciar a Live Activity). Os demais intents rodam na extensão. Todo intent registra o processo no log, para conferir no aparelho.
- Deployment target iOS 26.0, Swift 5 language mode (migração para Swift 6 no ROADMAP).
- O painel web é opcional; o app funciona sem ele. Config pública em `/api/config`, comandos autenticados em `/api/command/:id`.
- Painel publicado na Vercel: projeto `drivelab-painel` (time Hobby do usuário), raiz `DriveLab/web`, produção em https://drivelab-painel.vercel.app. Deploy feito pelo MCP da Vercel a partir da branch `claude/clever-gauss-oq1inx`. `DRIVELAB_TOKEN` ainda não definido (comandos respondem 503 até o usuário criar o token nas variáveis do projeto). O proxy da nuvem bloqueia *.vercel.app; teste com a ferramenta `web_fetch_vercel_url` do MCP.

## Validação
- Linux (nuvem do Claude Code, sem Swift instalado): `sudo scripts/linux-swift.sh` baixa a imagem oficial `swift:6.2-noble` do Docker Hub (download.swift.org é bloqueado pelo proxy) e roda `swift test` via chroot. Último resultado: 18 testes, 17 passaram, 1 pulado (internet), 0 falhas; compila sem avisos em Swift 6. Para checar só sintaxe dos arquivos SwiftUI: `swiftc -parse arquivo.swift` dentro do chroot.
- Painel: `cd web && npm test && npm run lint && npm run build`.
- `api.open-meteo.com` é bloqueado na nuvem: o clima só pode ser testado no aparelho ou no CI.
- macOS: `scripts/build.sh all`. CI: `.github/workflows/drivelab-ios.yml`.
- Logs do CI ficam na branch `claude/drivelab-ci-reports` (o proxy da nuvem não lê a API de Actions): `git fetch origin claude/drivelab-ci-reports && git show FETCH_HEAD:xcodebuild-summary.txt`.
- O status dos jobs pode ser lido por `gh api repos/celebreobras/mogi/commits/<sha>/check-runs`.

## Pendências conhecidas (atualize ao resolver)
- GitHub Actions bloqueado por "account is locked due to a billing issue" (ação do usuário em github.com/settings/billing).
- Primeira compilação real com SDK da Apple ainda não ocorreu: espere ajustes de compilação na primeira rodada.
- Nenhum teste no veículo ainda. Resultados entram em COMPATIBILITY.md.
