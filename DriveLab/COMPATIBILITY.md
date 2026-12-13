# Compatibilidade: Drive Lab × iPhone (iOS 27) × Tracker 2026 (MyLink)

Duas partes: **o que a pesquisa indica** (antes de testar) e **o que foi medido no carro** (preenchido depois dos testes). Fontes completas em [RESEARCH.md](RESEARCH.md).

## 1. Expectativa por recurso

| Recurso | Oficial? | Requisito | Expectativa no Tracker 2026 | Confiança |
|---|---|---|---|---|
| Widgets `systemSmall` no Dashboard do CarPlay | Sim (iOS 26+) | Nenhum entitlement | Devem aparecer | Alta (doc. Apple) |
| Botões/toggles de widget (App Intent) | Sim | Tela touch | Devem funcionar; widget pode aparecer **esmaecido** por não ser app CarPlay | Média: a documentação é ambígua → teste `w.probe.tap` |
| Tocar fora do botão para abrir o app | Só para apps CarPlay | Entitlement CarPlay | **Não funciona** | Alta |
| Atualização periódica dos widgets | Sim | Orçamento de 40–70 recargas/dia | Clima a cada ~30 min; toques não gastam orçamento | Alta |
| Widgets com iPhone bloqueado | Sim | Dados sem proteção classe A/B | Devem funcionar (o app usa App Group e Keychain "após primeiro desbloqueio") | Média |
| Live Activity de estacionamento | Sim (iOS 26+) | Nenhum entitlement; `.supplementalActivityFamilies([.small])` | Deve aparecer; **sem toque** | Alta |
| Áudio pelo carro + Reproduzindo | Sim | Nenhum | Deve funcionar | Alta |
| Vídeo na central via AirPlay (carro parado) | Sim (iOS 26.4/27) | Montadora com "video in car" | **Improvável**: nenhuma montadora anunciou; nada da GM | Média |
| App de vídeo com navegação na central | Sim (iOS 27) | Entitlement `carplay-video` (pedido à Apple, programa pago) + carro compatível | **Fora de alcance** com conta gratuita | Alta |
| Navegador web na central | **Não existe caminho oficial** | — | Não disponível; o navegador fica no iPhone | Alta |
| CarPlay Ultra | Só montadoras parceiras | — | GM não está na lista | Média |

### Sobre o CarTV
O CarTV (e APTV, Sidecar) mostrava vídeo em qualquer carro por um método não documentado, que funcionou só no iOS 27.0.x e **foi bloqueado pela Apple no iOS 27.2**. Apps parecidos foram removidos da App Store. Outras soluções dependem de jailbreak, TrollStore ou entitlements privados. O Drive Lab não tenta reproduzir isso: viola as regras da Apple e as restrições de segurança do veículo.

### Sobre o futuro do CarPlay na GM
A GM manteve o CarPlay nos carros a combustão atuais, mas sinalizou abandonar a projeção na nova plataforma de 2028. Não há cronograma para o Tracker brasileiro. Um carro já vendido com CarPlay continua com ele.

## 2. Roteiro de testes no veículo

O mesmo roteiro está no app: **Laboratório → Roteiro de testes no veículo**. Lá você marca o resultado (passou, parcial, falhou, indisponível) com uma nota, e o botão de compartilhar gera um relatório em Markdown para colar aqui.

Antes de começar: abra o app, adicione os 5 widgets (Ajustes → Geral → CarPlay → veículo → Widgets) e faça os testes **com o carro parado**.

| ID | Área | Teste | Como |
|---|---|---|---|
| w.gallery | Widgets | Widgets aparecem na lista do CarPlay | Ajustes → Geral → CarPlay → veículo → Widgets |
| w.display | Widgets | Widgets exibidos na central | Anote se aparecem esmaecidos |
| w.probe.tap | Widgets | Toque no widget Diagnóstico | Toque em Testar; o contador deve subir |
| w.weather.switch | Widgets | Alternar cidade no widget Clima | Toque em Alternar |
| w.parking | Widgets | Iniciar e encerrar estacionamento | Iniciar, aguardar 1 min, Encerrar |
| w.command | Widgets | Comando HTTP pelo widget | Confira o status HTTP exibido |
| w.locked | Widgets | Widgets com iPhone bloqueado | Repita os toques bloqueado |
| w.refresh | Widgets | Atualização automática | 30 min com a central ligada |
| la.parking | Live Activity | Atividade de estacionamento no CarPlay | Iniciar pelo app; ver no Dashboard |
| m.audio | Mídia | Áudio pelo sistema do carro | Clipe de teste |
| m.nowplaying | Mídia | Informações em Reproduzindo | Título e controles na central |
| m.airplay | Mídia | Destino AirPlay de vídeo do carro | Anote se a central aparece |
| m.video | Mídia | Vídeo na central com carro parado | Vídeo, só áudio ou erro |
| d.route | Sistema | Rota de áudio identificada como CarPlay | Laboratório → Áudio |
| d.screens | Sistema | Telas externas detectadas | Laboratório → Telas e cenas |
| c.wired | Conexão | CarPlay com cabo | Repita o roteiro por USB |
| c.wireless | Conexão | CarPlay sem fio | Anote quedas e atrasos |

**Dica do widget Diagnóstico:** cada toque registra em qual processo a ação rodou (app ou extensão), o modo de renderização (`fullColor`, `accented`, `vibrant`), se o fundo aparece e se o App Group está ativo. Isso responde, no próprio carro, à dúvida da documentação sobre widgets esmaecidos.

## 3. Resultados medidos

> Ainda não há testes no veículo. O app não foi instalado (ver INSTALLATION.md). Cole aqui o relatório exportado pelo Laboratório.

| Data | iOS | Conexão | Resumo | Relatório |
|---|---|---|---|---|
| — | — | — | — | — |
