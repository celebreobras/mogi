# Drive Lab • 0.1

Experimento pessoal para iPhone e widgets do CarPlay. O primeiro teste é ver **Clima no trajeto** e **Tempo na vaga** na tela do carro. Não procure um ícone do Drive Lab na grade do CarPlay.

## Comece no Mac

1. Descompacte o ZIP. Use uma versão do Xcode compatível com o iOS 27 do aparelho. Instale o componente iOS e um simulador iOS 26 ou posterior, de preferência 27. O app tem mínimo iOS 17 para permitir testar a interação no telefone.
2. Abra **DriveLab.xcodeproj**, selecione o esquema **DriveLab** e um iPhone simulado. Rode com ⌘R. Não há pacotes a resolver, certificados manuais ou chaves de API. Para uma validação automatizada, abra o Terminal na pasta descompactada e rode `bash verificar.command`. Com internet, `bash verificar.command --live` também consulta as duas cidades. O script cria uma compilação temporária para simulador e verifica se a extensão e a mídia estão dentro do app. Ele não instala no aparelho.
3. Abra o app ao menos uma vez. No simulador, adicione os dois widgets pequenos à Tela de Início. Teste os controles. Para explorar o CarPlay, tente **I/O → External Displays → CarPlay** no Simulator ou use o CarPlay Simulator disponível nas ferramentas adicionais da Apple. A disponibilidade e os menus variam com o runtime. O simulador não comprova compatibilidade da central.
4. Para instalar no telefone, em **Xcode → Settings → Accounts** adicione sua Conta Apple. Em **Signing & Capabilities** de **DriveLab** e **DriveWidgets**, marque assinatura automática e selecione o mesmo **Personal Team**. Se o identificador já existir, altere apenas **LAB_ID** nas configurações de compilação do PROJETO para algo único como `br.dev.seunome.drivelab123`. A extensão acrescenta `.widgets`. Não adicione App Groups nem capabilities do CarPlay.
5. Conecte o iPhone, confirme a confiança no Mac, ative o Modo de Desenvolvedor em Ajustes → Privacidade e Segurança se solicitado e confirme após reiniciar. Selecione o aparelho no Xcode e rode ⌘R. Se o iOS pedir confiança no desenvolvedor, confira Ajustes → Geral → VPN e Gerenciamento de Dispositivo. Na conta gratuita o perfil expira em 7 dias. Volte a executar via Xcode mantendo os identificadores. Não é necessário publicar.
6. Com a Tracker estacionada, conecte o CarPlay. No iPhone, vá a **Ajustes → Geral → CarPlay → [seu veículo] → Widgets**. Adicione os dois widgets e, se possível, deixe-os no topo das pilhas. Na central, deslize para a direita a partir do painel até a área de widgets. A disposição depende da tela.

## Roteiro de aceitação

| Onde | Ação | O que observar |
|---|---|---|
| iPhone | Trocar cidade e tocar em Atualizar clima | Cidade, temperatura em °C, condição e data da estimativa da API |
| iPhone | Após uma consulta bem-sucedida, desconectar a rede e atualizar | Em cache com data original. Cidade nunca consultada mostra indisponibilidade |
| Widget | Tocar em Alternar duas vezes | São Bernardo → Alphaville → São Bernardo. Cada ação solicita uma nova consulta. A escolha no app é independente |
| Widget | Iniciar, esperar 65 segundos e Encerrar | Última parada de 1 min. O sistema pode reduzir a frequência da exibição do contador |
| App | Solicitar atualização dos widgets | O botão confirma o pedido. A execução é agendada pelo WidgetKit |
| Tracker | Repetir Alternar e Iniciar/Encerrar | Anotar se há resposta ao toque. Um toque fora dos botões não abre o app |
| Laboratório | Digitar um site HTTPS e tocar em Ir | Página no iPhone. Testar voltar, avançar e endereço inválido |
| Laboratório | Reproduzir o clipe e conferir o seletor AirPlay | Comparar o contador no telefone e na central. Registrar vídeo, só áudio ou ausência de destino |

Se os widgets não aparecerem, abra o app após a instalação e confira primeiro a galeria do iPhone. Se também faltarem ali, confira a assinatura da extensão e a fase Embed App Extensions no Xcode. Se só faltarem na Tracker, confira o veículo selecionado, a versão do sistema e reconecte o CarPlay. Registre a versão do iOS, versão do MyLink, conexão USB ou sem fio e resultado com o iPhone bloqueado e desbloqueado. Teste qualquer interação com o veículo parado.

## Decisões e limites

- **WidgetKit.** O CarPlay aceita a família systemSmall desde o iOS 26. O fundo é removível. Ações de botão em centrais com toque usam App Intents. A abertura do app no painel exigiria integração CarPlay própria. Centrais sem toque exibem informação sem interação. O iOS também pode condicionar ações a desbloqueio. Live Activities são uma alternativa futura para sessões em andamento.
- **Estado.** As ações são compiladas só na extensão. O WidgetKit pede nova timeline ao concluir a ação. As instâncias de um mesmo widget usam o mesmo estado local da extensão, inclusive no iPhone. O app possui outro armazenamento. Ele apenas pede recarga via WidgetCenter. Sem sincronização entre processos, App Groups, GPS ou dados do câmbio. O temporizador é manual, não paga estacionamento, não envia alertas e não substitui um comprovante. Usa o relógio do sistema e arredonda para baixo em minutos.
- **Rede.** Core/Model.swift consulta Open-Meteo por HTTPS, com coordenadas regionais fixas, timeout de 6 segundos e cache por local. O widget pede nova consulta em 30 minutos ou 15 após falha. O sistema determina o momento real. A hora é a do modelo no fuso do aparelho. O widget compacto mostra apenas a hora e indica Cache em falhas. Confira a data no app antes de usar uma estimativa antiga. Dados de [Open-Meteo](https://open-meteo.com/) sob [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), temperatura arredondada e códigos WMO traduzidos. Uso pessoal não comercial. O serviço recebe o IP e as coordenadas da região selecionada. Sem servidor Vercel, credenciais ou mensalidade. Uma API própria só seria útil para integrar serviços privados, guardar segredos ou normalizar outros dados.
- **Web.** WKWebView efêmera no iPhone, com navegação HTTPS, sem abas nem suporte dedicado a downloads ou pop-ups. Os sites acessados recebem as solicitações normais do navegador. Os templates públicos de CarPlay não oferecem uma superfície de navegador geral. WidgetKit não hospeda WKWebView ou um player contínuo. Estar estacionado não muda essas restrições.
- **Mídia.** O teste local usa AVPlayer, VideoPlayer e AVRoutePickerView. O clipe sintético de 20 s tem um tom baixo e contador. AirPlay de vídeo exige suporte explícito da central a vídeo no carro. Não foi possível confirmar esse recurso para a Tracker 2026. Uma rota de áudio, espelhamento genérico ou a presença de CarPlay não bastam. A central pode limitar a reprodução a áudio. O catálogo de um app de vídeo na tela do carro exige integração com templates e autorização com.apple.developer.carplay-video, ausente nesta versão. Não há YouTube integrado, reprodução em segundo plano configurada ou detecção de veículo estacionado. Um app de áudio dedicado com ícone e catálogo também exigiria a autorização apropriada.

## Projetos estudados

- [WidgetExamples](https://github.com/pawello2222/WidgetExamples) organiza exemplos por mecanismo, incluindo compartilhamento por App Group e deep links. Aqui dois providers isolam a atualização por rede da atualização por ação. O caminho com App Group foi descartado para simplificar a assinatura pessoal. Um deep link não criaria uma cena do CarPlay.
- [Backyard Birds da Apple](https://github.com/apple/sample-backyard-birds) usa Button com AppIntent para modificar o estado e WidgetConfigurationIntent para selecionar entidades. Para dois locais fixos, um botão alterna o local sem exigir configuração ou SwiftData. Não foi incorporado código desses repositórios.

## Referências

[Widgets no CarPlay](https://developer.apple.com/documentation/widgetkit/adding-standby-and-carplay-support-to-your-widget) · [Interatividade](https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities) · [Orçamento de atualizações](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date/) · [Guia CarPlay](https://developer.apple.com/download/files/CarPlay-Developer-Guide.pdf) · [Vídeo no iOS 27, WWDC26](https://developer.apple.com/videos/play/wwdc2026/212/) · [Conta pessoal](https://developer.apple.com/help/account/basics/about-your-developer-account/) · [API](https://open-meteo.com/en/docs)

## Validação desta entrega

Na nuvem Linux, Swift 6.1.2 compilou e executou Core/Model.swift com Tests/Check.swift. As duas consultas reais retornaram HTTP 200. Passaram os testes de estacionamento, cache, erro HTTP, JSON inválido, arredondamento e alternância. O parser Swift leu os fontes da interface e da extensão. Foram conferidos os vínculos do projeto, esquema, plists, catálogos, vídeo e áudio. A compilação com SDK Apple, renderização SwiftUI, assinatura, execução dos intents e teste no MyLink continuam pendentes. O script do Mac foi verificado sintaticamente, sem executar xcodebuild no Linux.
