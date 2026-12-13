# Roadmap

Ordem pensada para chegar o mais rápido possível a um app instalado e testado no carro.

## Fase 1: primeira compilação real (bloqueada por ação do usuário)
- [ ] **Usuário:** remover o bloqueio de cobrança do GitHub (Settings → Billing and licensing). Sem isso, nenhum job do Actions roda.
- [ ] Rodar o workflow com `macos-26` e com `xcode-27`; corrigir os erros de compilação de SwiftUI/WidgetKit (o núcleo já compila e passa nos testes no Linux; as telas nunca passaram pelo compilador da Apple).
- [ ] Ver os testes no simulador e o IPA de verificação.
- [ ] Alternativa se o GitHub continuar bloqueado: compilar direto no Mac via Remote Control (`scripts/build.sh all`).

## Fase 2: instalação no iPhone (precisa do Mac uma vez)
- [ ] **Usuário:** Conta Apple no Xcode, Modo Desenvolvedor, pareamento, `Config/Local.xcconfig` com `DEVELOPMENT_TEAM`.
- [ ] `scripts/install-device.sh` e confirmar no Laboratório: App Group ativo, Live Activities permitidas.
- [ ] Configurar `claude remote-control` no Mac para renovações semanais pelo celular.

## Fase 3: testes no Tracker
- [ ] Rodar o roteiro (COMPATIBILITY.md) com cabo e sem fio; exportar o relatório e registrar no repositório.
- [ ] Decidir com base no resultado do widget Diagnóstico: se o widget aparecer esmaecido e sem toque, marcar `.disfavoredLocations([.carPlay])` nos widgets que dependem de toque e reforçar os que são só leitura.
- [ ] Ajustar intervalos de atualização com base no consumo real de orçamento.

## Fase 4: painel web (opcional)
- [x] Deploy na Vercel: https://drivelab-painel.vercel.app (projeto `drivelab-painel`, raiz `DriveLab/web`).
- [ ] **Usuário:** criar `DRIVELAB_TOKEN` (≥ 16 caracteres) em Vercel → drivelab-painel → Settings → Environment Variables e fazer redeploy; salvar o mesmo token no app (Laboratório → Ajustes).
- [ ] Conferir no Safari do iPhone se https://drivelab-painel.vercel.app/api/ping abre sem pedir login da Vercel (se pedir, desligar Vercel Authentication em Settings → Deployment Protection).
- [ ] Colocar a URL `/api/config` no app (Laboratório → Ajustes) ou em `DRIVE_CONFIG_URL`.
- [ ] Cadastrar comandos reais (ex.: automações de casa via webhook) com `DRIVELAB_FORWARD_<ID>`.

## Melhorias técnicas
- [ ] Migrar o app para Swift 6 language mode (o núcleo já compila sem avisos em Swift 6).
- [ ] Testes de interface (XCUITest) e testes de App Intents (App Intents Testing, iOS 27).
- [ ] Avaliar a `WebView`/`WebPage` nativas do SwiftUI (iOS 26) no lugar da `WKWebView` embrulhada.
- [ ] Widget configurável de clima (escolher local por `AppIntentConfiguration`).
- [ ] Controle (`ControlWidget`) para iniciar o estacionamento pela Central de Controle.
- [ ] Histórico de estacionamento com exportação.

## Fora de alcance (com conta gratuita ou por regra da Apple)
- App CarPlay com tela própria na central (templates): exige entitlement concedido pela Apple.
- Vídeo navegável na central: entitlement `carplay-video` + carro com "video in car".
- Navegador na central: não existe caminho oficial.
- Widgets atualizados por push: push não é permitido na conta gratuita.
- Distribuição por TestFlight ou App Store: fora do objetivo do projeto.

Se um dia o projeto aderir ao Apple Developer Program (pago), as portas que abrem são: pedido de entitlement CarPlay (ex.: categoria áudio ou driving task), TestFlight para instalar sem Mac e assinatura de 1 ano.
