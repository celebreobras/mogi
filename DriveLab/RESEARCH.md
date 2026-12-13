# Pesquisa técnica (dezembro de 2026)

Pesquisa feita em 13/12/2026 para a versão 0.2, sem confiar nas conclusões da versão anterior. Três frentes foram investigadas em paralelo. Cada afirmação tem um rótulo de confiança e o link da fonte.

**Rótulos:** CONFIRMED/CONFIRMADO = lido na fonte primária (documentação da Apple, PDF oficial, transcrição da WWDC, README do projeto). LIKELY/PROVÁVEL = imprensa confiável, trecho de busca ou dedução forte. UNVERIFIED/NÃO VERIFICADO = não confirmado ou fontes em conflito.

**Limitação honesta:** a rede da sessão bloqueou vários sites (macrumors, 9to5mac, docs.github.com, sites de montadoras). Nesses casos o rótulo é no máximo LIKELY. Vale repetir a checagem quando surgirem novas versões do iOS.

## Resumo em 10 pontos

1. **Widgets no CarPlay funcionam sem entitlement** desde o iOS 26, só no tamanho `systemSmall`. Botões com App Intent executam em telas touch (o MyLink é touch). Tocar fora dos botões **não abre** o app, porque isso exige ser um app CarPlay.
2. **Live Activities aparecem no CarPlay** (iOS 26) sem entitlement, só para exibição, sem toque.
3. **Vídeo oficial no CarPlay** (iOS 26.4 + iOS 27) exige carro parado **e** suporte "video in car" da montadora. Nenhuma montadora anunciou suporte até agora. É improvável no Tracker 2026.
4. **Apps de vídeo com navegação na tela do carro** exigem o entitlement `com.apple.developer.carplay-video`, concedido pela Apple mediante pedido. Na prática exige o programa pago.
5. **Navegador na tela do carro não existe por via oficial**, nem parado. O CarPlay só aceita templates fixos.
6. **CarTV** era um app da App Store cujo truque (vídeo em qualquer carro) funcionou só no iOS 27.0.x e foi bloqueado pela Apple no 27.2. APTV e Sidecar seguiram o mesmo caminho. Copiar a técnica não é viável nem permitido.
7. **Conta gratuita**: instala pelo Xcode por 7 dias, até 3 apps e 10 App IDs por semana. App Groups e Background Modes são permitidos; Push, iCloud, Siri e WeatherKit não.
8. **Instalar só pelo iPhone, de forma oficial, não é possível** com conta gratuita. O caminho oficial exige o Mac (que pode ser comandado pelo celular via Claude Code Remote Control). SideStore é alternativa não oficial, com riscos.
9. **GitHub Actions** compila de graça em repositório público, inclusive com Xcode 27 (label `xcode-27`). Ele compila e testa, mas não consegue assinar com conta gratuita.
10. **GM**: os carros a combustão atuais mantêm o CarPlay. A GM sinalizou abandonar a projeção na plataforma de 2028, sem cronograma para o Tracker brasileiro.

---

## Parte 1 — CarPlay para desenvolvedor terceiro (iOS 26 e 27)

**Como ler os rótulos:**
- **CONFIRMED** = está na documentação oficial da Apple, no PDF ou na transcrição de uma sessão da WWDC.
- **LIKELY** = imprensa confiável ou inferência forte a partir da documentação.
- **UNVERIFIED** = não consegui confirmar.

**Limitação:** macrumors.com, 9to5mac.com e wwdc.ai estão bloqueados na rede desta sessão, então só vi esses sites pelos resultados de busca. Por isso os fatos que dependem deles estão no máximo como LIKELY. Para ler os textos completos, esses domínios precisam ser liberados nas configurações de rede da sessão.

**Fontes principais:**
- [DG] CarPlay Developer Guide, edição de out/2026: https://developer.apple.com/download/files/CarPlay-Developer-Guide.pdf
- [S216] WWDC25 "Turbocharge your app for CarPlay": https://developer.apple.com/videos/play/wwdc2025/216
- [S212] WWDC26 "Rev up your CarPlay app": https://developer.apple.com/videos/play/wwdc2026/212/
- [SB] artigo "Adding StandBy and CarPlay support to your widget": https://developer.apple.com/documentation/widgetkit/adding-standby-and-carplay-support-to-your-widget
- [CP] página CarPlay para desenvolvedores: https://developer.apple.com/carplay/

---

### 1. WidgetKit no CarPlay

- **Desde quando.** Widgets chegaram ao CarPlay no iOS 26 (no CarPlay Ultra também). `WidgetLocation.carPlay` existe desde o iOS 26.0. **CONFIRMED** ([DG] p.10; https://developer.apple.com/documentation/widgetkit/widgetlocation)
- **Família.** Somente `systemSmall`, que o sistema amplia para caber na tela. Aparece à esquerda do Dashboard (à direita em carros com volante à direita), em pilhas, em cor cheia e sem fundo. **CONFIRMED** ([SB]; [DG] p.10)
- **Entitlement.** Não precisa. "Your app does not need to be a CarPlay app to support widgets." Qualquer widget small aparece "with no changes required". **CONFIRMED** ([DG] p.3 e p.10; [CP])
- **Interatividade (Button/Toggle com AppIntent).**
  - Em carro com tela touch, botões e toggles executam a ação. **CONFIRMED** ([SB], tabela "Buttons and toggles functional: Touchscreen – Yes")
  - Se o app não é app CarPlay, o [SB] diz que o widget fica esmaecido ("dims it") para indicar que tocar nele não tem efeito. O texto fica ambíguo sobre os botões. Pela tabela, eles funcionam, mas isso precisa de teste real. **LIKELY**
- **Toque fora dos botões.**
  - Só abre o app se o app tiver integração CarPlay (ou seja, entitlement). Nesse caso abre o template CarPlay do app, via `widgetURL`/`Link`.
  - Sem integração, o toque não faz nada.
  - **CONFIRMED** ([SB]; [DG] p.10)
- **Tela sem touch (botão giratório/touchpad).** Widget e botões ficam inativos e não abrem o app nem no carro nem no iPhone. **CONFIRMED** ([SB])
- **Como o usuário adiciona.** iPhone > Ajustes > Geral > CarPlay > [carro] > Widgets. **CONFIRMED** ([DG] p.10; [S216])
- **APIs para adaptar o widget:**
  - `.disfavoredLocations([.carPlay], for: [.systemSmall])` (iOS 17+). O widget não some: vai para um grupo "não otimizado para CarPlay" e, se o usuário adicionar mesmo assim, a interação fica desativada. **CONFIRMED** ([DG]; https://developer.apple.com/documentation/swiftui/widgetconfiguration/disfavoredlocations(_:for:))
  - `containerBackgroundRemovable(_:)`. Se for `false`, o widget fica inelegível para contextos sem fundo. **CONFIRMED** (https://developer.apple.com/documentation/swiftui/widgetconfiguration/containerbackgroundremovable(_:))
  - `@Environment(\.widgetRenderingMode)` (iOS 16+) e `showsWidgetContainerBackground` (iOS 15+). No CarPlay o widget é exibido em cor cheia. **CONFIRMED** (https://developer.apple.com/documentation/widgetkit/preparing-widgets-for-additional-contexts-and-appearances)
  - `supportedMountingStyles(_:)` (iOS 26) **não serve para CarPlay**: a documentação diz que "only has an effect… in visionOS". **CONFIRMED** (https://developer.apple.com/documentation/swiftui/widgetconfiguration/supportedmountingstyles(_:))
- **Diretrizes que afetam o design.** A Apple pede para marcar o CarPlay como disfavored nestes casos. **CONFIRMED** ([DG] p.5)
  - Jogos, ou widget que se atualiza a cada toque (mais de 6 toques/atualizações).
  - Widget que depende de proteção de dados classe A ou B. Ele não funciona porque o iPhone costuma estar bloqueado durante o uso do CarPlay.
  - Widget cujo propósito principal é abrir um app que não é app CarPlay.
- **Orçamento de atualização.**
  - Tipicamente 40–70 recargas por dia para um widget visto com frequência (cerca de 15–60 min).
  - Ações por AppIntent (botão/toggle) não consomem orçamento.
  - App em "Now Playing" também fica isento.
  - Não há regra específica para o CarPlay. **CONFIRMED** (https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date)
- **iOS 27.** Nenhuma API nova de widget para o CarPlay. A sessão WWDC26 277 "WidgetKit foundations" só cita o CarPlay e traz a nova família `systemExtraLargePortrait` no iOS 27. **CONFIRMED** (https://developer.apple.com/videos/play/wwdc2026/277)
- **Divergência na imprensa.** Parte da imprensa diz que o iOS 27 "abriu" widgets de terceiros no CarPlay. A Apple documenta suporte a terceiros desde o iOS 26. **UNVERIFIED** que algo tenha mudado (https://9to5mac.com/2026/07/22/heres-everything-new-for-carplay-in-ios-27/)

### 2. Live Activities no CarPlay

- **Como aparecem (iOS 26).** Aparecem automaticamente no Dashboard ou, se ele não estiver visível, como notificação na parte de baixo da tela. **CONFIRMED** ([S216]; [DG] p.11)
- **O que o app precisa fazer.**
  - Nenhum entitlement.
  - Suportar `.supplementalActivityFamilies([.small])` (iOS 18+, o mesmo tamanho do Smart Stack do Apple Watch).
  - Sem isso, o CarPlay usa as views compact leading/trailing da Dynamic Island.
  - **CONFIRMED** ([DG] p.11; https://developer.apple.com/documentation/swiftui/widgetconfiguration/supplementalactivityfamilies(_:))
- **Interatividade.** Nenhuma: "Live Activities in CarPlay are non-interactive." **CONFIRMED** ([S216])
- **iOS 27.** Não encontrei mudanças. **UNVERIFIED**

### 3. Vídeo no CarPlay

- **Linha do tempo.**
  - O "AirPlay video in the car", só com o carro parado, apareceu discretamente no site da Apple no ciclo do iOS 26 (jul/2025), mas não chegou no 26.0. **LIKELY** (https://www.macrumors.com/2025/07/06/ios-26-biggest-carplay-feature/)
  - As APIs de base chegaram no iOS 26.4: `CPSessionConfiguration.supportsVideoPlayback` e `CPPlaybackConfiguration`. **CONFIRMED** (https://developer.apple.com/documentation/carplay/cpsessionconfiguration)
  - A categoria "CarPlay video apps" foi anunciada na WWDC26 para o iOS 27. **CONFIRMED** ([S212]; [CP])
- **Funcionamento.**
  - Só com o carro parado e só em carros com o recurso "video in car", que a montadora integra via MFi. **CONFIRMED** ([CP]; [S212])
  - O carro pode desativar o vídeo a qualquer momento; nesse caso a reprodução continua só em áudio. **CONFIRMED** ([S212])
  - Até set/2026 nenhuma montadora tinha anunciado suporte. Não achei anúncio posterior. **LIKELY** (https://www.macrumors.com/2026/06/17/ios-27-adds-major-carplay-feature/)
- **Para um app de terceiro, há dois níveis:**
  - **Só espelhar por AirPlay.** "If your app supports AirPlay video streaming, no changes are needed": o usuário escolhe a tela do carro na hora de reproduzir. `AVPlayer.allowsExternalPlayback` já vem `true` por padrão, e `AVRoutePickerView` existe desde o iOS 11. **CONFIRMED** ([S212]; https://developer.apple.com/documentation/avfoundation/avplayer/allowsexternalplayback)
  - **Navegar pelo conteúdo na tela do carro.** Exige o entitlement `com.apple.developer.carplay-video` (iOS 27), suporte a AirPlay video e UI feita com templates do framework CarPlay (List, Grid, TabBar, Search, NowPlaying etc.). O app só aparece em carros que suportam vídeo. **CONFIRMED** (https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.carplay-video; https://developer.apple.com/documentation/carplay/video)
- **Contradição na combinação de entitlements.** A sessão [S212] manda incluir os entitlements de áudio e de vídeo juntos para o app aparecer sempre. Já a página do entitlement diz "In iOS 26.3 and later, you can't combine this entitlement with other CarPlay entitlements", e o [DG] diz que só EV charging + fueling podem ser combinados. A alternativa documentada é a categoria áudio, que permite "a mixture of audio and video" desde que suporte AirPlay video. **CONFIRMED** (contradição presente nas fontes oficiais)
- **Sessões da WWDC sobre CarPlay:**
  - WWDC26: só a 212 "Rev up your CarPlay app" é dedicada a CarPlay. **CONFIRMED**
  - WWDC25: 216 "Turbocharge your app for CarPlay". **CONFIRMED**
  - O "What's new in iOS 27" também cita o novo NowPlaying framework, que integra a reprodução ao CarPlay. **CONFIRMED** (https://developer.apple.com/ios/whats-new/)
- **Outras novidades do iOS 27 no framework.** `CPNowPlayingTemplate.allowsMiniPlayer` (MiniPlayer, iOS 27), `CPVoiceControlTemplate` liberado para todas as categorias, e painéis e compartilhamento de rota para apps de navegação. **CONFIRMED** ([S212])

### 4. Categorias e entitlements no iOS 27

- **Lista completa (chave → iOS mínimo).** **CONFIRMED** ([DG] p.14; https://developer.apple.com/documentation/bundleresources/entitlements)
  - Audio: `carplay-audio` (14)
  - Communication: `carplay-communication` (14)
  - Driving task: `carplay-driving-task` (16)
  - EV charging: `carplay-charging` (14)
  - Fueling: `carplay-fueling` (16)
  - Navigation: `carplay-maps` (12)
  - Parking: `carplay-parking` (14)
  - Public safety: `carplay-public-safety` (14, para órgãos públicos)
  - Quick food ordering: `carplay-quick-ordering` (14)
  - Video: `carplay-video` (27)
  - Voice-based conversational: `carplay-voice-based-conversation` (26.4)
  - Todas as chaves têm o prefixo `com.apple.developer.`
- **Como pedir.**
  1. Formulário em developer.apple.com/carplay, escolhendo a categoria.
  2. Aceitar o CarPlay Entitlement Addendum.
  3. A Apple analisa e atribui o entitlement à conta.
  4. Ativar no App ID, gerar um provisioning profile **manual** e desligar "Automatically manage signing".
  - **CONFIRMED** ([DG] p.13; https://developer.apple.com/documentation/carplay/preparing-your-ios-app-for-carplay-development)
  - Relatos nos fóruns falam em semanas de espera. **LIKELY** (https://developer.apple.com/forums/thread/848946)
- **Conta gratuita.** Na prática exige o Apple Developer Program pago. A Personal Team não tem acesso a Certificates, Identifiers & Profiles e só usa perfis gerenciados pelo Xcode, e a Apple diz que com assinatura automática "iOS doesn't install the app in CarPlay". Não há frase explícita da Apple dizendo "pago obrigatório". **LIKELY** (https://developer.apple.com/help/account/basics/developer-account-overview)
- **Simulador sem entitlement.**
  - O [DG] diz que "Xcode and Simulator require a Provisioning Profile that supports CarPlay". **CONFIRMED**
  - No iOS 27 / Xcode 27, o desenvolvimento CarPlay exige iPhone conectado e o CarPlay Simulator, que fica no Device Hub ou vem nas Additional Tools for Xcode. **CONFIRMED** (https://developer.apple.com/documentation/carplay/testing-your-app-in-carplay-simulator)
  - A opção "External Displays > CarPlay" do iOS Simulator sumiu ou abre tela preta no Xcode 27. **LIKELY** (https://developer.apple.com/forums/thread/834440)
  - Contornos antigos (colocar o entitlement no plist sem perfil) não são oficiais. **UNVERIFIED**
  - Widgets e Live Activities podem ser testados no CarPlay Simulator sem entitlement. **CONFIRMED** ([DG] p.9)

### 5. Navegador / WKWebView no CarPlay

- Não existe forma oficial, nem com o carro parado. A UI do CarPlay é um "fixed set of UI templates", nenhum template mostra conteúdo web, e usar um template não suportado gera exceção em tempo de execução. **CONFIRMED** ([DG] p.15; https://developer.apple.com/documentation/carplay)
- O único caminho para conteúdo arbitrário em vídeo é o AirPlay video com o carro parado. Ele é feito para vídeo; espelhar uma página web por ele é contorno, não caminho suportado. **LIKELY**
- Nada no iOS 26 ou 27 mudou isso. **CONFIRMED** (a lista de templates no [DG] de out/2026 não tem view web)

### 6. APIs relacionadas (nome e iOS mínimo)

- **WidgetKit, push por APNs.** `WidgetPushHandler`, `WidgetPushInfo` e `.pushHandler(_:)` são do iOS 26. Recebem só push por token (não por canal de broadcast) e consomem orçamento. **CONFIRMED** (https://developer.apple.com/documentation/widgetkit/updating-widgets-with-widgetkit-push-notifications)
- **Relevância e controles.** `WidgetRelevance` e `ControlWidget` são do iOS 18. **CONFIRMED**
- **App Intents.**
  - `supportedModes` / `IntentModes` (`.foreground`, `.background`) são do iOS 26.
  - `openAppWhenRun` e `ForegroundContinuableIntent` foram depreciados no iOS 26.
  - `@Parameter` é o atalho do property wrapper `IntentParameter` (iOS 16).
  - **CONFIRMED** (https://developer.apple.com/documentation/appintents/appintent/supportedmodes; https://developer.apple.com/documentation/appintents/appintent/openappwhenrun)
  - No iOS 27 entraram schemas de intents/entidades para a Siri, a View Annotations API e o App Intents Testing framework. **CONFIRMED** (https://developer.apple.com/ios/whats-new/)
- **Liquid Glass (todos iOS 26).** `glassEffect(_:in:)`, `GlassEffectContainer`, `Glass`, `.buttonStyle(.glass)` e `.glassProminent`. **CONFIRMED** (https://developer.apple.com/documentation/swiftui/glasseffectcontainer)
- **WebKit para SwiftUI (iOS 26).** `WebView` (struct do módulo WebKit) e `WebPage`. **CONFIRMED** (https://developer.apple.com/documentation/webkit/webkit-for-swiftui)
- **AVKit.** `AVRoutePickerView` (iOS 11), sem mudança relevante encontrada. **CONFIRMED** (disponibilidade); mudanças no 26/27: **UNVERIFIED**

### 7. CarPlay Ultra

- Para terceiros, conta só indiretamente: os mesmos apps do framework CarPlay, os widgets e as Live Activities funcionam lá, e apps de navegação ganham gestos multitoque. **CONFIRMED** ([CP]; [S216])
- Recursos exclusivos do Ultra (instrumentos, apps que controlam o carro) são para montadoras via MFi e "automaker apps", e não estão disponíveis para terceiros comuns. **CONFIRMED** ([CP])

### Observação

Apps CarPlay de áudio e vídeo também rodam no Apple HomeView sem mudanças. **CONFIRMED** ([DG] p.4)

---

## Parte 2 — CarTV, vídeo no CarPlay e Chevrolet Tracker 2026

**Como a pesquisa foi feita.** O WebFetch foi bloqueado pela rede da sessão em quase todos os sites (redmondpie, autoevolution, onejailbreak, cartv.app, chevrolet.com.br, biggo, nhtsa). Li direto só o GitHub e o **CarPlay Developer Guide (out/2026)**, que baixei de developer.apple.com e extraí o texto. O resto vem de resumos do WebSearch. Por isso muitos itens estão marcados como LIKELY ou UNVERIFIED. Para confirmar, os domínios acima precisam ser liberados.

---

### TÓPICO A: CarTV e apps de vídeo no CarPlay

#### O que é o CarTV
- É um app da **App Store**, "CarTV – M3U IPTV Player & Cast", ID 6800211040, da **Lyntra Technology Ltd**. Toca playlists M3U/M3U8, Jellyfin/Emby e vídeos locais no iPhone e no CarPlay, e espelha apps na tela do carro. A listagem pede iOS 18+. **LIKELY** (listagem vista só via busca): https://apps.apple.com/in/app/cartv-m3u-iptv-player-cast/id6800211040 ; https://cartv.app/
- O Redmondpie o descreve como app que reproduz vídeo no CarPlay por um caminho "alternativo à implementação padrão da Apple", com suporte a AirPlay e AirPlay Mirroring. **LIKELY**: https://www.redmondpie.com/how-to-play-youtube-netflix-video-in-apple-carplay/
- **Mecanismo técnico exato:** nenhuma fonte o descreve. O que se relata é que o CarTV, o APTV e o Cafari mostravam vídeo **em qualquer carro**, sem o recurso oficial "video in car", e só no iOS 27.0/27.0.1. **UNVERIFIED** (mecanismo): mesmo link do Redmondpie.
  - Uma hipótese: usar a entitlement oficial `carplay-video` mais algum desvio da checagem do carro. O que sustenta isso é o YouDash, que exige essa entitlement. Isso é inferência minha, **UNVERIFIED**.
  - Não há evidência de jailbreak, de abuso do CPMapTemplate nem de distribuição por web clip para o CarTV.
- **iOS 27.2 quebrou o método.** Usuários relatam tela preta, só áudio ou a mensagem "this car doesn't support video playback". O desenvolvedor confirmou ao Redmondpie que o workaround parou. **LIKELY**: https://onejailbreak.com/blog/cartv-video-playback-broke-for-most-users-on-ios-27-2/ ; Redmondpie (acima)
- **Saída da App Store.** O app teria saído em 23/out, voltado como v1.5.13 sem vídeo/navegador e depois sumido (404 na loja dos EUA). Só o OneJailbreak relata isso, com versões inconsistentes. **UNVERIFIED**: https://onejailbreak.com/blog/cartv-removed-from-app-store-after-carplay-video-block/
- **Possível confusão de nomes.** A URL da App Store do APTV contém o slug "cartv-cast-screen-video". **UNVERIFIED**: https://apps.apple.com/us/app/cartv-cast-screen-video/id6463870028

#### Apps e projetos parecidos

| App | Método | Exige | Situação na App Store / fonte | Selo |
|---|---|---|---|---|
| **APTV** | Navegador no app que carregava o YouTube no CarPlay | Nada além da App Store | Desenvolvedores dizem que a Apple desativou o recurso no iOS 27.2. Voltou sem vídeo/navegador (v1.5.13). Hoje anuncia vídeo oficial só com carro parado, iOS 27 e carro compatível (v2.4.10) | LIKELY. https://www.autoevolution.com/news/youtube-on-carplay-no-more-popular-app-aptv-no-longer-working-after-ios-272-277655.html ; https://apps.apple.com/co/app/aptv-car-tv-player-cast/id6476621657 |
| **Sidecar** (2025) | Navegador com vídeo | Nada além da App Store | Passou pela revisão por descuido. A Apple mandou remover em abril/2025 e ofereceu reembolso | CONFIRMED. https://9to5mac.com/2025/04/21/sidecar-app-removing-carplay-browser-and-video-playback-feature-refunds-available/ |
| **TDS CarPlay / TDS Video** | Código aberto. Os arquivos sugerem WKWebView, gravação de tela e túnel AirPlay | TestFlight ou IPA com certificado pago | A versão da App Store foi removida | LIKELY. https://github.com/thomasdye12/TDS-Carplay |
| **YouDash** | Injeta uma dylib no app do YouTube e move a interface para a cena do CarPlay | Sideload com perfil que autorize `com.apple.developer.carplay-video` ("sideload comum não fornece") | Fora da loja. Experimental, iOS 26.4–27.2, verificado só no 27.0.1 | CONFIRMED (README). https://raw.githubusercontent.com/sa4hnd/YouDash/main/README.md |
| **CarTube** | Via TrollStore, que preserva entitlements privadas | TrollStore | iOS 14.0–15.4.1. Repositório arquivado em abr/2025 | CONFIRMED. https://github.com/Avangelista/CarTube |
| **CarBridge** / **CarPlayEnable** | Tweaks que rodam qualquer app no CarPlay | Jailbreak | iOS antigos. Sem DRM (sem Netflix etc.) | LIKELY. https://ioshacker.com/cydia/carplayenable-tweak-lets-you-playback-video-and-audio-on-apple-carplay |
| **Carvia** | App da loja que alega rodar YouTube no iOS 27.2 em qualquer carro | Nada além da App Store | Uma única fonte relata | UNVERIFIED. https://onejailbreak.com/blog/carvia-app-restores-youtube-on-carplay-for-ios-27-2/ |

#### Posição oficial da Apple
- **CarPlay Developer Guide (out/2026)**, lido direto. **CONFIRMED**: https://developer.apple.com/download/files/CarPlay-Developer-Guide.pdf
  - A categoria "Video" existe. Os apps "ficam ocultos em veículos que não suportam reprodução de vídeo no CarPlay".
  - A entitlement é `com.apple.developer.carplay-video`, a partir do **iOS 27**.
  - Apps de vídeo "devem suportar AirPlay video streaming". Apps de áudio com vídeo também.
  - Apps de navegação: "a base view deve ser usada exclusivamente para desenhar um mapa". Apps de driving task: "vídeo em tempo real não é possível". Ou seja, usar o mapa ou essas categorias para mostrar vídeo viola as regras.
- A sessão WWDC26 212 diz que o recurso vale só em carros novos com "video in car" e com o carro parado. Quando o carro não permite, o vídeo vira só áudio. **CONFIRMED**: https://developer.apple.com/videos/play/wwdc2026/212/
- **Histórico.**
  - O iOS 26.4 trouxe código e beta do recurso, mas o lançamento depende das montadoras. **CONFIRMED**: https://www.macrumors.com/2026/02/18/ios-26-4-major-new-carplay-feature-revealed/
  - Não achei nenhuma montadora que tenha anunciado suporte. **LIKELY**: https://www.engadget.com/2211714/apple-reveal-carplay-video-playback-ios-27/ ; https://www.macrumors.com/2026/06/08/new-apple-carplay-features-ios-27/
  - Antes do iOS 27, a Apple nunca aprovou de propósito um app de vídeo para a tela do CarPlay. O caso Sidecar foi um descuido corrigido. **LIKELY**.

---

### TÓPICO B: Chevrolet Tracker 2026 (Brasil)

#### Multimídia
- O facelift 2026 traz **MyLink de 11"** e **painel digital de 8"** ("Chevy Virtual Cockpit"), da versão **LT para cima**. Tem CarPlay e Android Auto **sem fio**, Wi-Fi nativo e OnStar. **LIKELY** (várias fontes secundárias, sem acesso ao site oficial): https://garagem360.com.br/chevrolet-tracker-2026-precos-versoes/ ; https://www.autoo.com.br/chevrolet-tracker-2026-precos-consumo-e-equipamentos-do-suv/ ; https://www.cnnbrasil.com.br/auto/chevrolet-tracker-2026-ganha-novidades-visuais-e-edicao-de-100-anos/
- **Versão de entrada (AT):** a maioria das fontes diz MyLink de 8" com projeção sem fio. Uma fonte diz 11". **UNVERIFIED**, confirmar na ficha oficial: https://www.automaistv.com.br/novidades/chevrolet-tracker-2026-preco-versoes-e-equipamentos/
- O sistema é touchscreen, como em todo MyLink. **LIKELY**.
- Não encontrei matérias da Quatro Rodas, Motor1 ou Autoesporte nas buscas.

#### Recursos do iOS 26/27
- **Widgets e Live Activities:** o guia da Apple diz que são suportados "com iOS 26 no CarPlay" e não cita nenhum requisito do carro. Portanto devem funcionar no Tracker; interação com widgets depende de tela touch. **LIKELY**: guia da Apple (acima)
- **Vídeo via AirPlay com carro parado / apps de vídeo:** exige integração "video in car" pela montadora. Não há nenhuma declaração da GM sobre o tema. O Tracker muito provavelmente **não suporta** vídeo oficial. **LIKELY**.
- O vídeo no CarPlay não chegou ao Brasil no lançamento. **UNVERIFIED**: https://pasqualepillitteri.it/pt/news/16281/carplay-ios-27-novidades-carro
- **CarPlay Ultra:** a GM não está entre as marcas listadas. **LIKELY** que não exista no Tracker: https://9to5mac.com/2026/11/24/carplay-ultra-automakers/

#### Posição da GM sobre o CarPlay
- Os EVs (Blazer EV, Equinox EV) não têm CarPlay, inclusive no Brasil. **CONFIRMED / LIKELY**: https://www.macrumors.com/2026/09/21/gm-stance-on-apple-carplay/
- Em out/2025, Mary Barra indicou que os carros a combustão também perderiam a projeção, ligada à nova plataforma de computação de **2028**. A GM disse que os carros atuais mantêm o CarPlay. **CONFIRMED**: https://www.macrumors.com/2025/10/22/gm-phasing-out-carplay-all-cars/
- Em set/2026, a GM manteve o CarPlay numa janela própria na nova interface do Silverado/Sierra 2027 a combustão. **CONFIRMED**: https://www.carscoops.com/2026/09/2027-silverado-gmc-user-experience/ ; https://gmauthority.com/blog/2026/09/gm-didnt-change-its-apple-carplay-and-android-auto-strategy/
- Para o Tracker brasileiro não há cronograma. A GM Brasil não confirmou mudanças. **LIKELY**: https://www.automaistv.com.br/novidades/chevrolet-vai-tirar-apple-carplay-e-android-auto-de-todos-os-carros/

#### Problemas relatados por donos
- **Tracker 2025:** desconexões frequentes do Android Auto sem fio. A GM respondeu que "não identificou falha". **CONFIRMED** (reclamação): https://www.reclameaqui.com.br/chevrolet/desconexao-my-link-no-android-auto-na-tracker-2025_KRdH58u44QdeGGgc/
- **MyLink 3 (Onix/Tracker):** quedas no sem fio com aviso de interferência de Wi-Fi; com cabo não ocorre. **UNVERIFIED** (blog de instalador): https://reiaudio.com.br/android-auto-desconectando-no-mylink-3-da-chevrolet/
- **iOS 26:** relatos genéricos de ícones minúsculos/escala errada e quedas do CarPlay; desligar widgets às vezes ajuda. Nenhum é específico do Tracker. **UNVERIFIED** para o Tracker: https://communities.apple.com/pt/thread/256214884 ; https://communities.apple.com/pt/thread/256228091
- Não achei relatos de resolução ou exibição de widgets específicos do Tracker 2026.

---

**Conclusão prática.** O CarTV era um app da App Store cujo truque de vídeo em qualquer carro funcionou só no iOS 27.0.x e foi bloqueado no 27.2. Hoje o caminho oficial (entitlement `carplay-video` mais AirPlay, só com o carro parado) exige suporte "video in car" da montadora. Não há indício de que a GM ofereça isso no Tracker 2026. Já widgets e Live Activities do iOS 26 devem funcionar na tela MyLink.

---

## Parte 3 — Desenvolver e instalar com conta Apple gratuita, só pelo iPhone

Legenda: **CONFIRMADO** = li na fonte primária. **PROVÁVEL** = fonte secundária, trecho de busca ou dedução razoável. **NÃO VERIFICADO** = só comunidade ou fontes conflitantes.

Nesta sessão não consegui abrir docs.github.com, github.blog, docs.sidestore.io, faq.altstore.io, docs.codemagic.io nem bitrise.io (o acesso a esses domínios estava bloqueado). Para esses itens usei trechos de busca, e por isso o rótulo é no máximo PROVÁVEL.

---

### 1. Conta gratuita ("Personal Team")

- **Limites:** até 10 App IDs (cada um expira em 7 dias), até 3 dispositivos (7 dias), até 3 apps por dispositivo. O perfil de provisionamento expira 7 dias após a emissão, e aí é preciso recompilar e reinstalar. **CONFIRMADO**: https://developer.apple.com/support/compare-memberships/
- **O que a conta gratuita não tem:** acesso ao portal Certificates/Identifiers/Profiles, App Store Connect, TestFlight e Xcode Cloud. **CONFIRMADO** (tabela da mesma página).
- **Tabela "Supported capabilities (iOS)"**, coluna "Apple Developer" (conta gratuita). **CONFIRMADO**, extraído do HTML da página: https://developer.apple.com/help/account/reference/supported-capabilities-ios
  - **Permitidas:** App Groups, Background Modes, Data Protection, HealthKit, HomeKit, Inter-App Audio, Keychain Sharing, Maps, Wireless Accessory Configuration.
  - **Não permitidas:** Push Notifications, iCloud (CloudKit, Documents e KVS), Siri, Associated Domains, Sign in with Apple, App Attest, Network Extensions/Personal VPN, Time Sensitive Notifications, Game Center, In-App Purchase, WeatherKit.
- **WidgetKit:** não aparece na tabela porque não é uma capability. A extensão não precisa de entitlement especial; o compartilhamento de dados entre app e widget usa App Groups, que é permitido. **PROVÁVEL**: https://developer.apple.com/forums/thread/834802
- **App Intents:** não aparece na tabela e não verifiquei se é bloqueado. Só a capability "Siri" (SiriKit) é que fica bloqueada. **NÃO VERIFICADO**.
- **Cada extensão consome um App ID.** App + widget = 2 dos 10 App IDs. **PROVÁVEL**: https://faq.altstore.io/altstore-classic/app-ids (via busca)
- **Assinar sem dispositivo registrado:** o perfil exige o aparelho registrado no time, e na conta gratuita isso só acontece pelo Xcode com o aparelho conectado ou pareado. Não existe portal para registrar manualmente. **PROVÁVEL**: https://developer.apple.com/forums/thread/822948 e https://developer.apple.com/forums/thread/48547
- **`-allowProvisioningUpdates` em CI sem interface:** exige uma conta já adicionada em Xcode > Accounts. O caminho usual de CI usa chave da App Store Connect API (`-authenticationKeyPath`), e essa chave depende de App Store Connect, que a conta gratuita não tem.
  - Exigência da conta e caminho por chave: **PROVÁVEL**: https://developer.apple.com/forums/thread/764554 e https://developer.apple.com/forums/thread/742458
  - Ausência de App Store Connect na conta gratuita: **CONFIRMADO** (compare-memberships).
  - Login de Apple ID com 2FA num runner efêmero: não encontrei nenhum relato de que funcione. **NÃO VERIFICADO**.

### 2. GitHub Actions (macOS)

Fonte das imagens e labels: https://github.com/actions/runner-images (**CONFIRMADO**).

- **Imagens atuais:**
  - `macos-15` (arm64)
  - `macos-26` = `macos-latest` (arm64)
  - variantes `-intel` e `-large`
  - `xcode-27` / `xcode-27-xlarge` (arm64, roda macOS 27.0.1)
  - O macOS 14 foi aposentado.
- **Versões de Xcode por imagem** (**CONFIRMADO**):
  - `xcode-27`: Xcode 27.0, 27.1 (padrão) e 27.2, com SDK iOS 27.0, 27.1 e 27.2. Ou seja, existe sim imagem com SDK iOS 27. https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md
  - `macos-26`: Xcode 26.0.1 a 26.6 (sem iOS 27). https://github.com/actions/runner-images/blob/main/images/macos/macos-26-arm64-Readme.md
- **Xcode 27 está GA** desde 15/10/2026. Prova direta: o issue https://github.com/actions/runner-images/issues/15397 (**CONFIRMADO**). O changelog do GitHub (https://github.blog/changelog/2026-10-15-xcode-27-runner-image-generally-available) só apareceu na busca.
- **Preço:**
  - Runners padrão são grátis em repositórios públicos. **PROVÁVEL**: https://docs.github.com/en/billing/concepts/product-billing/github-actions (via busca)
  - No plano Free para repositórios privados: 2.000 min/mês, com multiplicador 10x para macOS, o que dá cerca de 200 min reais de macOS. **PROVÁVEL** (mesma fonte).
  - Runners `-large`/`-xlarge` são sempre cobrados. **PROVÁVEL** (mesma fonte).
  - Supor que o label `xcode-27` (sem sufixo) conta como runner padrão e é grátis em repositório público é dedução minha. **PROVÁVEL**.

### 3. IPA sem assinatura + instalação sem computador

- **Build sem assinatura:** `CODE_SIGNING_ALLOWED=NO` compila sem assinar; o resultado não é publicável e precisa ser reassinado. **PROVÁVEL**: https://developer.apple.com/forums/thread/764554
- **SideStore:** é um fork comunitário do AltStore, sem vínculo com a Apple. Reassina os apps com o certificado pessoal do usuário e usa uma "VPN especial" para "enganar" o iOS. **CONFIRMADO**: https://github.com/SideStore/SideStore
  - A Apple não endossa isso, e é um contorno do mecanismo de assinatura. Avalie o risco à conta e aos Termos.
- **LocalDevVPN removido da App Store:** só quem já baixou consegue reinstalar. **CONFIRMADO**: https://github.com/jkcoxson/LocalDevVPN
  - Alternativa da comunidade: modo Loopback do WireGuard. **NÃO VERIFICADO**.
- **Pairing file:** a instalação tradicional pede computador uma vez, com o iPhone plugado por cabo, via iloader. **CONFIRMADO**: https://github.com/nab138/iloader
  - O SideInstaller e o siboot dizem fazer tudo no próprio aparelho no iOS 27+ (a-Shell + WireGuard, pedindo Apple ID e senha). Projeto de terceiro, que alerta para forks maliciosos. **NÃO VERIFICADO**: https://github.com/FrizzleM/SideInstaller
  - Não há confirmação oficial do SideStore de suporte ao iOS 27. **NÃO VERIFICADO**.
- **Limites continuam valendo:** 3 apps, 10 App IDs e renovação a cada 7 dias (o SideStore renova no próprio aparelho). Extensões contam como App IDs, então widgets funcionam mas gastam cota. **PROVÁVEL** (fonte do AltStore, via busca).
- **AltStore Classic:** precisa do AltServer num Mac ou PC. **PROVÁVEL**: https://www.macrumors.com/2024/04/17/altstore-eu-alternative-app-marketplace/
- **AltStore PAL:** só para a União Europeia. **PROVÁVEL** (mesma fonte).
- **Brasil (acordo com o CADE):** a partir do iOS 26.5 existem marketplaces alternativos no Brasil. **CONFIRMADO**: https://developer.apple.com/support/app-distribution-in-brazil/ e https://www.apple.com/newsroom/2026/06/apple-announces-changes-to-ios-in-brazil/
  - Exige que o desenvolvedor seja membro do Apple Developer Program (pago) e aceite a licença atualizada. **CONFIRMADO**.
  - Exige notarização via App Store Connect. **CONFIRMADO**.
  - Comissão de 5% (CTC) sobre vendas de bens digitais. **CONFIRMADO**.
  - Conclusão: não serve para conta gratuita.
  - Distribuição direta pelo site do desenvolvedor: a página não trata disso. **NÃO VERIFICADO**.

### 4. Caminhos oficiais

- **Xcode + Personal Team:** instalação no aparelho é permitida na conta gratuita. **CONFIRMADO** (compare-memberships).
- **Pareamento sem fio (Xcode 27, Device Hub):**
  - Exige iOS 27 para parear sem fio; antes disso, cabo.
  - Exige Mac e iPhone na mesma rede Wi‑Fi.
  - **CONFIRMADO**: https://developer.apple.com/documentation/xcode/managing-your-simulated-and-physical-devices-in-device-hub
  - O iPhone com iOS 27 dispensa o cabo, mas precisa estar fisicamente na mesma rede.
- **Linha de comando:** `devicectl manage pair` (com cabo) e `devicectl device install app --device <id> <path>`. **CONFIRMADO**: https://developer.apple.com/documentation/xcode/interacting-with-devices-using-the-command-line
  - Instalar via VPN ou Tailscale, fora da LAN: **NÃO VERIFICADO**.
- **Serviços pagos:**
  - Xcode Cloud exige o Program pago; inclui 25 horas de computação por mês. **CONFIRMADO**: https://developer.apple.com/xcode-cloud/
  - TestFlight e App Store Connect: só para membros pagos. **CONFIRMADO** (compare-memberships).
- **fastlane match/gym:** o match depende do portal de certificados, que a conta gratuita não tem (**CONFIRMADO**, compare-memberships). O gym só empacota, e sem assinatura não instala. **PROVÁVEL**.

### 5. Claude Code Remote Control

Fonte de tudo abaixo: https://code.claude.com/docs/en/remote-control (**CONFIRMADO**).

- **O que é:** conecta claude.ai/code ou o app Claude (iOS/Android) a uma sessão que roda localmente na máquina. Sistema de arquivos, ferramentas e MCP continuam locais, então pode rodar `xcodebuild`/`devicectl` no Mac.
- **Requisitos:** planos Pro, Max, Ultra, Team ou Enterprise; não funciona com chave de API; login via `/login`.
- **Como iniciar:** `claude remote-control` (modo servidor, mostra QR code), `claude --remote-control` ou `/rc`.
- **Limitações:**
  - O Mac precisa ficar ligado e o processo `claude` rodando (use `tmux`/`screen`).
  - Em modo servidor, desiste depois de cerca de 10 minutos sem rede.
  - Pede "trust" do diretório (diálogo interativo).

### 6. XcodeGen vs Tuist

- **XcodeGen:** 2.49.1, lançada em 10/dez. O ano não aparece na página; deduzo 2026. **PROVÁVEL**: https://github.com/yonaskolb/XcodeGen/releases
  - Ativo, com CI testando Xcode 27.2 no runner `xcode-27`. **CONFIRMADO**: https://github.com/yonaskolb/XcodeGen/blob/master/.github/workflows/ci.yml
  - Compila e roda no Linux desde a 2.19.0, com job Linux no CI (`swift test`). **CONFIRMADO**: https://github.com/yonaskolb/XcodeGen/blob/master/CHANGELOG.md
  - Gerar `.xcodeproj` no Linux: os testes passam no Linux, mas não achei garantia oficial de saída idêntica. **PROVÁVEL**.
  - Uso recomendado: gerar o projeto a partir de YAML no próprio runner macOS (`brew install xcodegen`).
- **Tuist:** 4.221.x (canaries de 13/dez). **CONFIRMADO**: https://github.com/tuist/tuist/releases
  - A CLI roda no Linux desde fev/2026, mas `tuist generate` continua só no macOS. **PROVÁVEL**: https://tuist.dev/blog/2026/02/16/linux

### 7. Linux e alternativas de build macOS

- **SwiftUI/WidgetKit no Linux:** a Apple não distribui SwiftUI para Linux; só existem reimplementações experimentais (OpenSwiftUI etc.). No Linux dá para validar apenas lógica em Swift puro/Foundation via SwiftPM. **PROVÁVEL**: https://forums.swift.org/t/swiftui-for-linux-windows-and-web-still-experimental/85463 e https://github.com/OpenSwiftUIProject/OpenSwiftUI
- **Codemagic:** 500 min/mês grátis em macOS M2 para conta pessoal (não vale para Team). **PROVÁVEL**: https://docs.codemagic.io/billing/pricing/ (via busca)
- **Bitrise Hobby:** teria mudado de 300 créditos para 500 min de build em nov/2026, segundo rastreadores de terceiros. **NÃO VERIFICADO**: https://pricingsaas.com/companies/bitrise/diffs/2026W47
- **Em ambos,** instalar no iPhone continua dependendo de assinatura; sem conta paga, eles só compilam.

---

### Pipelines recomendados (do mais oficial ao menos)

1. **Mac + Personal Team + Remote Control (100% oficial).**
   - Código no GitHub; Claude Code no Mac via `claude remote-control` roda `xcodegen` → `xcodebuild` (assinatura automática, Personal Team) → `devicectl device install app`.
   - Exige pareamento inicial (sem fio no iOS 27, mesma rede Wi‑Fi) e o iPhone na mesma rede do Mac a cada instalação ou renovação semanal.
   - Uso físico do Mac: mínimo, provavelmente só o login no Xcode e o primeiro pareamento.
   - Widget + App Groups OK; push, iCloud e Siri não.
2. **CI no GitHub Actions (`xcode-27`, repo público, grátis) só para compilar e testar.**
   - `CODE_SIGNING_ALLOWED=NO`, testes no simulador, artefato `.app`/IPA.
   - A instalação continua sendo pelo item 1 ou 3. A assinatura com Personal Team não roda de forma confiável sem interface.
3. **IPA sem assinatura do CI + SideStore no iPhone (não oficial).**
   - Instalação e renovação no próprio aparelho, mas precisa de pairing file (computador uma vez, ou ferramentas on-device NÃO VERIFICADAS).
   - O LocalDevVPN saiu da App Store, então depende do contorno via WireGuard.
   - Limites: 3 apps e 10 App IDs (app + widget = 2).
   - Riscos: entregar credenciais da Apple a ferramentas de terceiros e termos da Apple.
4. **Pagar o Apple Developer Program** (fora do escopo de "sem assinatura"). Libera TestFlight, Xcode Cloud (25 h), App Store Connect API e CI totalmente sem interface.
   - Marketplace alternativo no Brasil e AltStore PAL não se aplicam: o primeiro exige o Program, o segundo é só UE.
