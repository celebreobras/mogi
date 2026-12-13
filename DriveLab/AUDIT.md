# Auditoria da versão 0.1 (recebida do ChatGPT)

A versão original está preservada, sem nenhuma alteração, na branch `claude/drivelab-v0.1-original` (commit `73529b4`). Esta auditoria explica o que foi encontrado e o que foi feito na 0.2.

## Resumo

A 0.1 era um bom esboço: compacta (cerca de 450 linhas de Swift), com intenção correta (widgets `systemSmall`, Open-Meteo, App Intents nos botões). Mas tinha **um defeito estrutural que impedia os widgets de funcionar como prometido** e várias fragilidades de projeto. A recomendação foi reconstruir, mantendo a ideia e os recursos (vídeo de teste e ícone).

## Achados

| # | Área | Achado | Gravidade | O que a 0.2 fez |
|---|---|---|---|---|
| 1 | Persistência | App e widgets usavam `UserDefaults.standard` **sem App Group**. Cada processo tem o seu `standard`, então o estacionamento iniciado no app não aparecia no widget e vice-versa. | Alta | App Group `group.$(LAB_ID)` nos dois alvos (permitido na conta gratuita) + `SharedStore` que detecta se o grupo está ativo e avisa no Laboratório |
| 2 | Projeto Xcode | `project.pbxproj` escrito à mão (objectVersion 56) com referências manuais de arquivos. Qualquer arquivo novo exigia editar o pbxproj, e um erro de ID quebra o projeto inteiro. | Alta | Gerador determinístico `scripts/generate_xcodeproj.py` com pastas sincronizadas (Xcode 16+, objectVersion 77). Arquivos novos entram sozinhos. Validado com parser OpenStep |
| 3 | Assinatura | Sem `DEVELOPMENT_TEAM` nem `MARKETING_VERSION`/`CURRENT_PROJECT_VERSION`. `LAB_ID` duplicado em dois build settings. | Média | `Config/Base.xcconfig` com `LAB_ID`, time e versões num único lugar; `Local.xcconfig` (fora do Git) para o Team ID |
| 4 | Concorrência | `static var title` mutável nos intents (erro no modo Swift 6). Estado global sem isolamento. | Média | `static let title: LocalizedStringResource`; `AppModel` `@MainActor @Observable`; núcleo compila sem avisos no modo Swift 6 |
| 5 | WebKit | `WKWebView` criado dentro de inicializador de `@State`, recriado a cada redesenho da view, perdendo histórico. Sem barra de endereço nem navegação real. | Média | `WebModel` dono da `WKWebView`, com KVO via Combine, política de navegação (só HTTPS), histórico, favoritos, tela cheia |
| 6 | Testes | `Tests/Check.swift` era um executável avulso, fora do Xcode e sem framework de teste. | Média | Pacote SwiftPM `DriveCore` + 18 testes XCTest (rodaram no Linux: 17 passaram, 1 pulado por exigir internet) |
| 7 | Widgets no CarPlay | Sem diagnóstico. Não havia como saber no carro se o toque executou, em qual processo e com qual modo de renderização. | Média | Widget **Diagnóstico** (contagem de toques, processo, modo de renderização, fundo, App Group) + registro de eventos |
| 8 | Erros de rede | Falha de rede virava "Dados indisponíveis" sem motivo. | Baixa | `HTTP.describe` com mensagens em português, cache com aviso, registro de duração e status |
| 9 | Privacidade | Manifests corretos para `UserDefaults` (CA92.1), mas sem a razão de App Group. | Baixa | Adicionado 1C8F.1 (dados compartilhados no App Group) |
| 10 | Info.plist | Sem `UIBackgroundModes` audio (o áudio parava ao bloquear a tela), sem `NSSupportsLiveActivities`. | Baixa | Ambos adicionados; `ITSAppUsesNonExemptEncryption = false` |
| 11 | Documentação | README citava "WWDC26 212" (a pesquisa confirmou que é uma sessão real: "Rev up your CarPlay app"), mas tratava vídeo no carro como provável no Tracker. | Info | Ver COMPATIBILITY.md: vídeo oficial depende da montadora; improvável no Tracker |
| 12 | Script | `verificar.command` chamava `xcodebuild` sem `set -o pipefail`, então uma falha podia sair como sucesso. | Baixa | `scripts/build.sh` com `pipefail`, cada etapa verifica o resultado |

## O que foi preservado
- O identificador `br.dev.lbj.drivelab1ec5b2` (evita gastar App ID novo na conta gratuita se já foi usado).
- `Signal.mp4` (clipe de teste H.264 960×540 + AAC, 20 s, gerado, sem direitos autorais de terceiros).
- O conceito dos widgets "Clima no trajeto" (São Bernardo ↔ Alphaville) e "Tempo na vaga".
- O ícone original foi substituído por um novo (gerado por `scripts/make_icon.py`), mas segue no histórico Git.
