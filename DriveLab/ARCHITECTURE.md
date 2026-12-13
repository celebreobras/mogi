# Arquitetura

## Visão geral

```
                    ┌──────────────── iPhone ────────────────┐
                    │                                         │
  Painel web  ◄─────┤  App Drive Lab            Extensão      │
  (Vercel,          │  (SwiftUI, 5 abas)        DriveWidgets  │──► CarPlay (Dashboard)
  opcional)         │       │                   (WidgetKit)   │    widgets + Live Activity
   /api/config      │       ▼                        ▼        │
   /api/command/:id │   ┌──────── App Group ─────────┐        │
                    │   │ UserDefaults compartilhado │        │
  Open-Meteo ◄──────┤   │ (clima, vaga, comandos,    │        │
  (clima)           │   │  log, diagnóstico)         │        │
                    │   └────────────────────────────┘        │
                    │   Keychain (tokens, grupo compartilhado)│
                    └─────────────────────────────────────────┘
```

O app e a extensão de widgets são **dois processos separados**. Eles não compartilham memória: tudo que um precisa saber do outro passa pelo **App Group** (um `UserDefaults` comum) ou pelo Keychain. Por isso quase toda a lógica fica no módulo `Core`, compilado nos dois.

## Camadas

| Pasta | Importa | Compilada em | Papel |
|---|---|---|---|
| `Sources/Core` | só Foundation | app, extensão, SwiftPM (Linux) | Regras e dados: clima, vaga, comandos, config remota, navegador (dados), log, diagnóstico, roteiro de testes |
| `Sources/SharedUI` | SwiftUI, WidgetKit, ActivityKit | app, extensão | Tema visual, telas dos widgets (as mesmas usadas nas prévias do app), Live Activity |
| `Sources/Intents` | AppIntents, WidgetKit | app, extensão | Ações dos botões dos widgets |
| `Sources/App` | SwiftUI, WebKit, AVKit, Network | app | As 5 abas, monitores de sistema, recursos |
| `Sources/Widgets` | WidgetKit, ActivityKit | extensão | Providers de timeline, configuração dos widgets e da Live Activity |

## Componentes do Core

- **SharedStore**: escolhe o App Group se ele existir de fato (`containerURL` não nulo) e cai para armazenamento local se não. Grava valores em JSON. Chaves versionadas (`drivelab.*.v1`) para permitir migração futura.
- **HTTP**: único ponto de saída de rede. Mede duração, registra método/host/caminho/status no log (nunca cabeçalhos nem corpo, para não vazar tokens) e traduz erros para português. Recusa URLs que não sejam HTTPS.
- **WeatherService**: Open-Meteo, timeout de 8 s, valida faixa de temperatura, guarda cache por local e devolve o cache com aviso se a rede falhar.
- **Parking**: início, fim, histórico (30 sessões).
- **CommandCenter**: comandos HTTP definidos pelo usuário ou pela config remota. Tipo "ação" ou "liga/desliga"; o estado do toggle só muda se o servidor responder 2xx. Tokens ficam no Keychain (`SecretStore`), nunca no JSON.
- **ConfigService**: baixa a config remota (HTTPS) e aplica locais, comandos e sites. A decodificação é tolerante: campo errado é ignorado, não derruba o app.
- **BrowserStore**: atalhos, favoritos, histórico e a regra que transforma o texto digitado em URL ou busca no Google.
- **EventLog**: anel de 300 eventos (app, widget, intent, rede, mídia, sistema), exportável.
- **Diagnostics / Compatibility**: contadores do widget Diagnóstico e o roteiro de testes do carro.

## Fluxo de um toque no widget (exemplo: Alternar cidade)

1. O usuário toca **Alternar** no widget Clima, no CarPlay.
2. O sistema executa `SwitchPlaceIntent.perform()` **no processo da extensão**.
3. O intent avança o local no `PlaceBook` (App Group), registra o evento no log e retorna.
4. O WidgetKit recarrega a timeline daquele widget automaticamente (toques não gastam orçamento).
5. O provider lê o novo local, busca o clima (ou usa o cache) e desenha a nova entrada.

Exceção: `ToggleParkingIntent` é um `LiveActivityIntent`, que o sistema roda **no processo do app**, porque só o app pode iniciar uma Live Activity. Na extensão, a chamada é desativada pela condição de compilação `WIDGET_EXTENSION`.

## Projeto Xcode

- Gerado por `scripts/generate_xcodeproj.py` (Python, sem dependências). IDs determinísticos: rodar duas vezes produz o mesmo arquivo, e o CI confere se o projeto commitado está atualizado.
- **Pastas sincronizadas** (Xcode 16+): o Xcode inclui automaticamente todo arquivo dentro da pasta. Basta criar o `.swift` na pasta certa.
- Configuração em `Config/Base.xcconfig` (+ `Local.xcconfig` opcional, fora do Git): identificador `LAB_ID`, time, versões, URL da config.
- Alvos: `DriveLab` (app, iOS 26.0) embute `DriveWidgets.appex`. Swift 5 language mode.

## Segurança e privacidade

- Sem APIs privadas. Sem coleta de dados; tudo fica no aparelho.
- Tokens só no Keychain (`kSecAttrAccessibleAfterFirstUnlock`, necessário porque o iPhone costuma ficar bloqueado no carro).
- Só HTTPS. O navegador converte `http` em `https` e bloqueia esquemas desconhecidos.
- Painel web: tokens comparados por hash em tempo constante; comandos de encaminhamento com URL e token só em variáveis de ambiente da Vercel.
- Manifests de privacidade (`PrivacyInfo.xcprivacy`) nos dois alvos.

## Painel web (`web/`)

Next.js 16 + TypeScript, sem dependências além de Next/React.

| Rota | Método | Autenticação | Função |
|---|---|---|---|
| `/` | GET | — | Simulador dos widgets, editor/validador do JSON de config, teste de endpoints |
| `/api/config` | GET | — | Config do app (`DRIVELAB_CONFIG` ou `config/drivelab.json`), cache de 60 s |
| `/api/ping` | GET | — | Saúde do servidor |
| `/api/command/:id` | POST | Bearer `DRIVELAB_TOKEN` | `echo` devolve o corpo; outros IDs encaminham para `DRIVELAB_FORWARD_<ID>` |

Variáveis em `web/.env.example`.
