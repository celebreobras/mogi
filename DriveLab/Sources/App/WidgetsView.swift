import SwiftUI
import WidgetKit

struct WidgetsView: View {
    @Environment(AppModel.self) private var model
    @State private var carPlayLook = false
    @State private var installed: [String]?
    @State private var editing: RemoteCommand?
    @State private var creating = false

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Os mesmos widgets que aparecem na central. Os botões abaixo executam as ações de verdade.")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Toggle("Simular aparência do CarPlay", isOn: $carPlayLook.animation(.smooth))
                            .font(.subheadline.weight(.medium))
                    }

                    LazyVGrid(columns: columns, spacing: 14) {
                        WidgetPreview(title: "Clima no trajeto", carPlay: carPlayLook) {
                            WeatherWidgetView(report: model.report ?? WeatherService().cached(model.place))
                        }
                        WidgetPreview(title: "Tempo na vaga", carPlay: carPlayLook) {
                            ParkingWidgetView(start: model.parkingStart, last: model.parkingHistory.first)
                        }
                        WidgetPreview(title: "Comando", carPlay: carPlayLook) {
                            let center = CommandCenter()
                            let command = model.commands.first ?? .demo
                            CommandWidgetView(command: command, isOn: center.isOn(command.id), last: center.lastResult(command.id))
                        }
                        WidgetPreview(title: "Painel rotativo", carPlay: carPlayLook) {
                            RotatingWidgetView(snapshot: rotating)
                        }
                        WidgetPreview(title: "Diagnóstico", carPlay: carPlayLook) {
                            ProbeWidgetView(activity: model.activity[WidgetKind.probe] ?? WidgetActivity(kind: WidgetKind.probe),
                                            shared: SharedStore.shared.isShared, rendered: Date())
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Button {
                            model.requestWidgetReload()
                        } label: {
                            Label("Solicitar atualização dos widgets", systemImage: "arrow.triangle.2.circlepath")
                                .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glass)
                        if let at = model.widgetsRequestedAt {
                            Text("Pedido enviado às \(at.formatted(date: .omitted, time: .standard)). O WidgetKit decide quando executar.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }

                    InstalledSection(installed: installed) {
                        installed = await model.installedWidgets()
                    }

                    CommandsSection(editing: $editing, creating: $creating)

                    HowToSection()
                }
                .padding(20)
            }
            .background(DL.canvas)
            .navigationTitle("Widgets")
            .task {
                installed = await model.installedWidgets()
                // Mantém as prévias em dia quando um botão executa uma ação.
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(1))
                    model.reload()
                }
            }
            .sheet(item: $editing) { command in
                CommandEditor(original: command, isNew: false)
            }
            .sheet(isPresented: $creating) {
                CommandEditor(original: RemoteCommand(title: "", url: "https://"), isNew: true)
            }
        }
    }

    private var rotating: RotatingSnapshot {
        let center = CommandCenter()
        let command = model.commands.first
        return RotatingSnapshot(
            page: RotatingPage(rawValue: Diagnostics().rotation) ?? .weather,
            date: Date(),
            report: model.report ?? WeatherService().cached(model.place),
            parkingStart: model.parkingStart,
            lastParking: model.parkingHistory.first,
            command: command,
            commandResult: command.flatMap { center.lastResult($0.id) },
            lastEvent: model.events.first)
    }
}

/// Moldura de prévia no tamanho de um widget pequeno (aprox. 170 × 170 pt).
private struct WidgetPreview<Content: View>: View {
    let title: String
    let carPlay: Bool
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            content
                .padding(14)
                .frame(height: 170)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(carPlay ? Color.black : DL.surface)
                )
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(DL.hairline, lineWidth: carPlay ? 0 : 0.5))
                .environment(\.colorScheme, carPlay ? .dark : .light)
            Text(title).font(.caption.weight(.medium)).foregroundStyle(.secondary).padding(.leading, 4)
        }
    }
}

private struct InstalledSection: View {
    let installed: [String]?
    let refresh: () async -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Eyebrow("Instalados neste iPhone")
                Spacer()
                Button("Verificar") { Task { await refresh() } }.font(.caption.weight(.semibold))
            }
            if let installed {
                if installed.isEmpty {
                    Text("Nenhum widget do Drive Lab instalado. Adicione pela Tela de Início ou em Ajustes → Geral → CarPlay → veículo → Widgets.")
                        .font(.footnote).foregroundStyle(.secondary)
                } else {
                    ForEach(installed, id: \.self) { Text($0).font(.footnote) }
                    Text("A lista vem do WidgetKit. Anote se os widgets do CarPlay também aparecem aqui.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            } else {
                ProgressView()
            }
        }
    }
}

private struct CommandsSection: View {
    @Environment(AppModel.self) private var model
    @Binding var editing: RemoteCommand?
    @Binding var creating: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Eyebrow("Comandos HTTP")
                Spacer()
                Button { creating = true } label: { Label("Novo", systemImage: "plus") }
                    .font(.caption.weight(.semibold))
            }
            Text("Webhooks, automações residenciais ou a API do painel. Somente HTTPS. Tokens ficam no Keychain do iPhone.")
                .font(.footnote).foregroundStyle(.secondary)
            VStack(spacing: 0) {
                ForEach(model.commands) { command in
                    let local = model.isLocal(command)
                    Button {
                        if local { editing = command }
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: command.symbol).frame(width: 24).foregroundStyle(DL.electric)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(command.title).font(.subheadline.weight(.medium))
                                Text("\(command.method.rawValue) \(URL(string: command.url)?.host ?? command.url)")
                                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer()
                            Text(local ? "Local" : (command.id == RemoteCommand.demo.id ? "Exemplo" : "Painel"))
                                .font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if command != model.commands.last { Divider() }
                }
            }
        }
    }
}

private struct HowToSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow("Na central")
            Text("1. Ajustes → Geral → CarPlay → seu veículo → Widgets.\n2. Adicione os widgets do Drive Lab e coloque o Diagnóstico no topo de uma pilha.\n3. Na central, deslize até a área de widgets e teste com o veículo parado.")
                .font(.footnote).foregroundStyle(.secondary)
            Text("Toques fora dos botões não abrem o app: isso exige integração CarPlay com autorização da Apple.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }
}

struct CommandEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let original: RemoteCommand
    let isNew: Bool

    @State private var draft: RemoteCommand
    @State private var token = ""
    @State private var testResult: String?

    init(original: RemoteCommand, isNew: Bool) {
        self.original = original
        self.isNew = isNew
        _draft = State(initialValue: original)
    }

    private static let symbols = ["bolt.fill", "lightbulb.fill", "garage", "door.garage.closed", "house.fill",
                                  "fan.fill", "thermometer.medium", "lock.fill", "bell.fill", "paperplane.fill",
                                  "antenna.radiowaves.left.and.right", "car.fill"]

    private var valid: Bool {
        !draft.title.trimmingCharacters(in: .whitespaces).isEmpty
            && URL(string: draft.url).map(HTTP.isAllowed) == true
            && (draft.kind == .action || (draft.offURL ?? "").isEmpty || URL(string: draft.offURL ?? "").map(HTTP.isAllowed) == true)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Identificação") {
                    TextField("Nome", text: $draft.title)
                    Picker("Ícone", selection: $draft.symbol) {
                        ForEach(Self.symbols, id: \.self) { Label($0, systemImage: $0).tag($0) }
                    }
                    Picker("Tipo", selection: $draft.kind) {
                        Text("Ação única").tag(RemoteCommand.Kind.action)
                        Text("Liga/desliga").tag(RemoteCommand.Kind.toggle)
                    }
                }
                Section("Requisição") {
                    Picker("Método", selection: $draft.method) {
                        ForEach(RemoteCommand.Method.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    TextField(draft.kind == .toggle ? "URL para ligar" : "URL", text: $draft.url)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Corpo JSON (opcional)", text: Binding(get: { draft.body ?? "" }, set: { draft.body = $0.isEmpty ? nil : $0 }), axis: .vertical)
                        .font(.footnote.monospaced()).textInputAutocapitalization(.never).autocorrectionDisabled()
                    if draft.kind == .toggle {
                        TextField("URL para desligar (opcional)", text: Binding(get: { draft.offURL ?? "" }, set: { draft.offURL = $0.isEmpty ? nil : $0 }))
                            .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                        TextField("Corpo para desligar (opcional)", text: Binding(get: { draft.offBody ?? "" }, set: { draft.offBody = $0.isEmpty ? nil : $0 }), axis: .vertical)
                            .font(.footnote.monospaced()).textInputAutocapitalization(.never).autocorrectionDisabled()
                    }
                }
                Section {
                    Picker("Autenticação", selection: $draft.auth) {
                        Text("Nenhuma").tag(RemoteCommand.Auth.none)
                        Text("Token próprio").tag(RemoteCommand.Auth.bearer)
                        Text("Token do painel").tag(RemoteCommand.Auth.panel)
                    }
                    if draft.auth == .bearer {
                        SecureField(isNew ? "Token (Bearer)" : "Novo token (deixe vazio para manter)", text: $token)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                    }
                } header: {
                    Text("Autenticação")
                } footer: {
                    Text("O token é enviado como \"Authorization: Bearer\" e guardado no Keychain, nunca no registro.")
                }
                Section {
                    Button("Testar agora") {
                        Task {
                            commit()
                            await model.run(draft)
                            testResult = CommandCenter().lastResult(draft.id)?.summary
                        }
                    }
                    .disabled(!valid)
                    if let testResult { Text(testResult).font(.footnote).foregroundStyle(.secondary) }
                }
                if !isNew {
                    Section {
                        Button("Excluir comando", role: .destructive) {
                            model.delete(original)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(isNew ? "Novo comando" : "Editar comando")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") { commit(); dismiss() }.disabled(!valid)
                }
            }
        }
    }

    private func commit() {
        draft.title = draft.title.trimmingCharacters(in: .whitespaces)
        draft.url = draft.url.trimmingCharacters(in: .whitespaces)
        model.save(draft, token: token.isEmpty ? nil : token)
    }
}
