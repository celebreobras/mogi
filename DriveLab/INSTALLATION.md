# Instalação

Este guia separa seis coisas que costumam ser confundidas. Cada uma tem requisitos diferentes:

| Etapa | O que é | Onde acontece | Precisa de |
|---|---|---|---|
| 1. **Compilar** | Transformar o código em um app (`.app`) | macOS com Xcode (Mac ou nuvem) | Nada da Apple; grátis no GitHub Actions em repositório público |
| 2. **Assinar** | Carimbar o app com um certificado que o iPhone aceite | Mac com Xcode logado na sua Conta Apple | Conta Apple (gratuita serve) + iPhone registrado no seu Personal Team |
| 3. **Gerar IPA** | Empacotar o app num arquivo `.ipa` | macOS | Nada; mas IPA **sem assinatura válida não instala** |
| 4. **Instalar** | Colocar o app no iPhone | Mac → iPhone (cabo ou Wi-Fi) | Etapas 1 e 2 |
| 5. **Renovar** | A assinatura gratuita vale **7 dias**; depois o app não abre | Mac → iPhone | Repetir 1, 2 e 4 (os dados do app são mantidos) |
| 6. **Ver no CarPlay** | Widgets, Live Activity e áudio na central | iPhone → carro | Adicionar os widgets nos Ajustes do iPhone |

**Resumo honesto:** com conta Apple gratuita, **não existe caminho oficial para instalar só pelo iPhone**. O Mac é indispensável para a etapa 2. A boa notícia: depois da configuração inicial, você comanda o Mac pelo celular (Claude Code Remote Control) e não precisa sentar na frente dele.

---

## Caminho A (oficial, recomendado): Mac + Remote Control

### Configuração inicial — uma vez, na frente do Mac (≈ 15 min)

1. **Xcode 26 ou 27** instalado (App Store do Mac). Abra uma vez para instalar os componentes.
2. **Conta Apple no Xcode:** Xcode → Settings → Accounts → **+** → Apple ID. Aparece um time chamado "*Seu Nome* (Personal Team)".
3. **iPhone no Modo Desenvolvedor:** no iPhone, Ajustes → Privacidade e Segurança → Modo Desenvolvedor → ativar (reinicia o iPhone). A opção só aparece depois que o iPhone foi conectado a um Mac com Xcode pelo menos uma vez.
4. **Parear o iPhone:** com cabo na primeira vez, ou sem fio (iOS 27 + Xcode 27, mesma rede Wi-Fi) em Window → Devices and Simulators (Device Hub no Xcode 27).
5. **Clonar o repositório** e criar o arquivo do time:
   ```bash
   git clone https://github.com/celebreobras/mogi.git && cd mogi/DriveLab
   cp Config/Local.xcconfig.example Config/Local.xcconfig
   # edite DEVELOPMENT_TEAM com o ID do Personal Team (10 letras/números)
   ```
   Onde achar o ID: Xcode → Settings → Accounts → seu Apple ID → selecione o Personal Team. Ou rode `scripts/install-device.sh` uma vez: o erro mostra os times disponíveis.
6. **Primeira instalação:** `scripts/install-device.sh`. Se o identificador `br.dev.lbj.drivelab1ec5b2` já estiver em uso por outra conta, troque `LAB_ID` no `Local.xcconfig` (ex.: `br.dev.seunome.drivelab42`).
7. **Confiar no desenvolvedor:** no iPhone, Ajustes → Geral → VPN e Gerenciamento de Dispositivo → seu e-mail → Confiar.
8. **Remote Control:** no Terminal do Mac, dentro da pasta do repositório:
   ```bash
   tmux new -s drivelab      # mantém rodando se o Terminal fechar
   claude remote-control     # mostra um QR code; abra no app Claude do iPhone
   ```
   Requisitos: plano Pro/Max (você tem Max), Mac ligado e sem dormir (Ajustes do Sistema → Bateria/Energia → impedir repouso automático), e o processo `claude` rodando.

### Dia a dia — só pelo iPhone

- No app Claude do iPhone, abra a sessão do Mac e peça: *"rode scripts/install-device.sh"*. O Claude compila, assina e instala.
- **Renovação semanal:** a cada 7 dias o app deixa de abrir. Peça a reinstalação da mesma forma. Os dados do app são preservados.
- **Limitação física:** a instalação sem fio exige o iPhone **na mesma rede Wi-Fi do Mac**. Fora de casa, a instalação não funciona (instalar por VPN/Tailscale não foi verificado).

### Limites da conta gratuita que afetam o Drive Lab

- O app usa **2 App IDs** (app + extensão de widgets). O limite é 10 novos App IDs a cada 7 dias. Reinstalar com o mesmo `LAB_ID` não gasta App ID novo.
- Máximo de **3 apps** instalados por conta gratuita no mesmo iPhone.
- Recursos não disponíveis: notificações push (logo, sem push para widgets), iCloud, Siri, WeatherKit (por isso o clima vem do Open-Meteo).

---

## Caminho B: compilação na nuvem (GitHub Actions)

O workflow `.github/workflows/drivelab-ios.yml` compila e testa a cada push, **de graça** porque o repositório é público. Ele gera:
- Resultado dos testes e da compilação para simulador e iPhone.
- `DriveLab-unsigned.ipa` (assinatura ad-hoc, **não instala** diretamente: serve para conferir que compila ou para o caminho C).
- Logs publicados na branch `claude/drivelab-ci-reports` (para que uma sessão do Claude na nuvem consiga ler os erros).

**Situação atual:** os jobs não iniciam. O GitHub responde *"The job was not started because your account is locked due to a billing issue"*. Isso pode acontecer em conta Free (cartão antigo expirado, cobrança pendente, verificação). Para resolver: github.com → Settings → **Billing and licensing** (veja avisos e forma de pagamento), ou support.github.com. Não é necessário assinar nada; basta remover o bloqueio.

Para rodar manualmente com Xcode 27: aba Actions → "Drive Lab iOS" → Run workflow → runner `xcode-27`.

---

## Caminho C (não oficial): SideStore

O SideStore reinstala e renova apps no próprio iPhone usando sua Conta Apple. **Não é da Apple, não é endossado por ela** e pede a senha da sua Conta Apple para um software de terceiros.

- Exige um "pairing file" gerado **uma vez** por um computador (com cabo).
- O app auxiliar LocalDevVPN saiu da App Store; as alternativas da comunidade não foram verificadas.
- Suporte oficial do SideStore ao iOS 27 não foi confirmado.
- Os mesmos limites valem (7 dias, 3 apps, 10 App IDs).

Recomendação: use apenas se aceitar o risco. O Drive Lab não depende disso, e este projeto não automatiza esse caminho.

---

## Ver no CarPlay

1. Abra o Drive Lab uma vez no iPhone (registra os widgets e confirma o App Group no Laboratório).
2. iPhone → Ajustes → Geral → CarPlay → *Tracker* → **Widgets** → adicione os widgets do Drive Lab.
3. Conecte ao carro. Os widgets ficam no Dashboard (área à esquerda).
4. Siga o roteiro em [COMPATIBILITY.md](COMPATIBILITY.md) e registre os resultados em Laboratório → Roteiro de testes.

---

## Problemas comuns

| Sintoma | Causa provável | Solução |
|---|---|---|
| `No Account for Team` / `Signing requires a development team` | `DEVELOPMENT_TEAM` vazio ou conta não adicionada no Xcode | Passo 2 e 5 da configuração |
| `Failed to register bundle identifier` | O `LAB_ID` já pertence a outra conta | Troque `LAB_ID` no `Local.xcconfig` |
| `Maximum App ID limit reached` | Mais de 10 App IDs novos em 7 dias | Aguarde ou reutilize o mesmo `LAB_ID` |
| `Untrusted Developer` ao abrir | Falta confiar no certificado | Passo 7 |
| App fecha ao abrir depois de uma semana | Assinatura de 7 dias expirou | Reinstale (`scripts/install-device.sh`) |
| Laboratório mostra "App Group: Indisponível" (ou o widget Diagnóstico mostra "isolado") | Grupo não entrou no perfil | Xcode → alvo → Signing & Capabilities → confira App Groups em **ambos** os alvos; reinstale |
| Widgets não aparecem na lista do CarPlay | App nunca aberto, ou iOS < 26 | Abra o app; confirme iOS 26+ |
| Widget aparece esmaecido no carro | Comportamento da Apple para apps sem integração CarPlay | Esperado; teste se os botões ainda funcionam (widget Diagnóstico) |
| `devicectl` não encontra o iPhone | iPhone em outra rede, bloqueado ou sem Modo Desenvolvedor | Mesma Wi-Fi, desbloqueie, confira o Modo Desenvolvedor |
