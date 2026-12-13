import SwiftUI
import ActivityKit

struct LabView: View {
    @Environment(AppModel.self) private var model
    @State private var installed: [String] = []

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink { CompatibilityView() } label: {
                        LabRow(symbol: "checklist", title: "Roteiro de testes no veículo", value: compatSummary)
                    }
                    NavigationLink { EventLogView() } label: {
                        LabRow(symbol: "list.bullet.rectangle", title: "Registro de eventos", value: "\(model.events.count)")
                    }
                    ShareLink(item: report) {
                        LabRow(symbol: "square.and.arrow.up", title: "Compartilhar relatório", value: nil)
                    }
                } footer: {
                    Text("O relatório reúne sistema, widgets, testes e as últimas requisições. Cole numa conversa com o Claude para análise.")
                }

                Section("Sistema") {
                    InfoRow("iOS", DeviceInfo.system)
                    InfoRow("Modelo", DeviceInfo.model)
                    InfoRow("Drive Lab", DeviceInfo.appVersion)
                    InfoRow("Identificador", DeviceInfo.bundleID)
                    InfoRow("App Group", SharedStore.shared.isShared ? "Ativo" : "Indisponível", ok: SharedStore.shared.isShared)
                    InfoRow("Live Activities", ActivityAuthorizationInfo().areActivitiesEnabled ? "Permitidas" : "Desativadas",
                          ok: ActivityAuthorizationInfo().areActivitiesEnabled)
                }

                Section("Conexão") {
                    InfoRow("Estado", model.connectivity.summary, ok: model.connectivity.online)
                    if let at = model.connectivity.changedAt { InfoRow("Última mudança", at.shortTime) }
                }

                Section {
                    ForEach(model.audio.outputs) { port in InfoRow(port.name, port.kind, ok: port.kind == "Carro (CarPlay)" ? true : nil) }
                    if model.audio.outputs.isEmpty { Text("Nenhuma saída").foregroundStyle(.secondary) }
                    InfoRow("Mudanças de rota", "\(model.audio.changes) · \(model.audio.lastReason)")
                } header: {
                    Text("Áudio")
                } footer: {
                    Text("Com o CarPlay conectado e áudio ativo, a saída deve aparecer como \"Carro (CarPlay)\".")
                }

                Section {
                    ForEach(model.scenes.scenes) { scene in
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(scene.role) · \(scene.state)").font(.subheadline)
                            Text(scene.screen).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Telas e cenas")
                } footer: {
                    Text("O CarPlay só cria uma cena para apps com autorização CarPlay. Sem ela, apenas a janela do app aparece aqui.")
                }

                Section("Widgets") {
                    ForEach(WidgetKind.all, id: \.self) { kind in
                        let a = model.activity[kind] ?? WidgetActivity(kind: kind)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(WidgetKind.title(kind)).font(.subheadline)
                            Text("Timelines \(a.timelineCount) · \(a.lastTimeline?.relativeShort ?? "nunca") · Toques \(a.tapCount) · \(a.lastTap?.relativeShort ?? "nunca")")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    ForEach(installed, id: \.self) { InfoRow("Instalado", $0) }
                    Button("Zerar contadores") {
                        Diagnostics().reset()
                        model.reload()
                    }
                }

                Section {
                    NavigationLink { SettingsView() } label: { LabRow(symbol: "gearshape", title: "Ajustes", value: nil) }
                }
            }
            .navigationTitle("Laboratório")
            .refreshable {
                model.reload()
                installed = await model.installedWidgets()
            }
            .task { installed = await model.installedWidgets() }
        }
    }

    private var compatSummary: String {
        let s = Compatibility().summary
        return "\(s[.pass] ?? 0) ok · \(s[.fail] ?? 0) falhas · \(s[.pending] ?? 0) pendentes"
    }

    private var report: String {
        let header = [
            "Data: \(Date().formatted(date: .abbreviated, time: .standard))",
            "\(DeviceInfo.system) · \(DeviceInfo.model) · Drive Lab \(DeviceInfo.appVersion)",
            "App Group: \(SharedStore.shared.isShared ? "ativo" : "indisponível") · Rede: \(model.connectivity.summary)",
            "Áudio: " + model.audio.outputs.map { "\($0.name) (\($0.kind))" }.joined(separator: ", "),
            "Cenas: " + model.scenes.scenes.map(\.role).joined(separator: ", "),
            "Widgets instalados: " + (installed.isEmpty ? "nenhum" : installed.joined(separator: ", ")),
        ] + WidgetKind.all.map { kind in
            let a = model.activity[kind] ?? WidgetActivity(kind: kind)
            return "\(WidgetKind.title(kind)): \(a.timelineCount) timelines, \(a.tapCount) toques"
        }
        let events = model.events.prefix(40).map { e in
            "\(e.date.formatted(date: .omitted, time: .standard)) [\(e.source.rawValue)] \(e.ok ? "OK" : "FALHA") \(e.title) \(e.detail)"
        }
        return Compatibility().report(header: header) + "\n\n## Últimos eventos\n\n```\n" + events.joined(separator: "\n") + "\n```\n"
    }
}

private struct LabRow: View {
    let symbol: String
    let title: String
    let value: String?
    var body: some View {
        HStack {
            Label(title, systemImage: symbol)
            Spacer()
            if let value { Text(value).font(.caption).foregroundStyle(.secondary) }
        }
    }
}

private struct InfoRow: View {
    let label: String
    let value: String
    let ok: Bool?
    init(_ label: String, _ value: String, ok: Bool? = nil) {
        self.label = label
        self.value = value
        self.ok = ok
    }
    var body: some View {
        HStack {
            Text(label)
            Spacer()
            if let ok { StatusDot(color: ok ? DL.positive : DL.caution) }
            Text(value).foregroundStyle(.secondary).multilineTextAlignment(.trailing).textSelection(.enabled)
        }
        .font(.subheadline)
    }
}

// MARK: - Registro

struct EventLogView: View {
    @Environment(AppModel.self) private var model
    @State private var filter: LogEvent.Source?
    @State private var onlyFailures = false

    private var items: [LogEvent] {
        model.events.filter { (filter == nil || $0.source == filter) && (!onlyFailures || !$0.ok) }
    }

    var body: some View {
        List {
            Section {
                Picker("Origem", selection: $filter) {
                    Text("Todas").tag(LogEvent.Source?.none)
                    ForEach(LogEvent.Source.allCases, id: \.self) { Text($0.title).tag(LogEvent.Source?.some($0)) }
                }
                Toggle("Somente falhas", isOn: $onlyFailures)
            }
            Section {
                if items.isEmpty { Text("Nenhum evento.").foregroundStyle(.secondary) }
                ForEach(items) { e in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            StatusDot(color: e.ok ? DL.positive : DL.negative)
                            Text(e.title).font(.subheadline.weight(.medium))
                            Spacer()
                            if let ms = e.durationMs { Text("\(ms) ms").font(.caption2).monospacedDigit().foregroundStyle(.secondary) }
                        }
                        if !e.detail.isEmpty { Text(e.detail).font(.caption).foregroundStyle(.secondary).textSelection(.enabled) }
                        Text("\(e.source.title) · \(e.date.formatted(date: .abbreviated, time: .standard))")
                            .font(.caption2).foregroundStyle(.tertiary)
                    }
                }
            }
        }
        .navigationTitle("Registro")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    ShareLink(item: EventLog.shared.export()) { Label("Exportar", systemImage: "square.and.arrow.up") }
                    Button("Limpar registro", role: .destructive) {
                        EventLog.shared.clear()
                        model.reload()
                    }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .refreshable { model.reload() }
    }
}

// MARK: - Compatibilidade

struct CompatibilityView: View {
    @State private var entries = Compatibility().entries
    @State private var selected: CompatTest?

    private var areas: [String] {
        var seen = Set<String>()
        return Compatibility.catalog.map(\.area).filter { seen.insert($0).inserted }
    }

    var body: some View {
        List {
            ForEach(areas, id: \.self) { area in
                Section(area) {
                    ForEach(Compatibility.catalog.filter { $0.area == area }) { test in
                        let entry = entries[test.id]
                        Button { selected = test } label: {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(test.title).font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                                    if let note = entry?.note, !note.isEmpty {
                                        Text(note).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                                    }
                                }
                                Spacer()
                                ResultBadge(result: entry?.result ?? .pending)
                            }
                        }
                    }
                }
            }
            Section {
                Button("Recomeçar roteiro", role: .destructive) {
                    Compatibility().reset()
                    entries = [:]
                }
            }
        }
        .navigationTitle("Roteiro de testes")
        .sheet(item: $selected) { test in
            CompatEditor(test: test) { entries = Compatibility().entries }
        }
    }
}

private struct ResultBadge: View {
    let result: CompatResult
    private var color: Color {
        switch result {
        case .pass: DL.positive
        case .partial: DL.caution
        case .fail: DL.negative
        case .pending, .unavailable: .secondary
        }
    }
    var body: some View {
        Text(result.title).font(.caption2.weight(.semibold)).foregroundStyle(color)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(color.opacity(0.12), in: Capsule())
    }
}

private struct CompatEditor: View {
    @Environment(\.dismiss) private var dismiss
    let test: CompatTest
    let saved: () -> Void
    @State private var result: CompatResult
    @State private var note: String

    init(test: CompatTest, saved: @escaping () -> Void) {
        self.test = test
        self.saved = saved
        let entry = Compatibility().entry(test.id)
        _result = State(initialValue: entry.result)
        _note = State(initialValue: entry.note)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Como testar") { Text(test.how).font(.subheadline) }
                Section("Resultado") {
                    Picker("Resultado", selection: $result) {
                        ForEach(CompatResult.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
                Section("Observação") {
                    TextField("Ex.: funciona só com o iPhone desbloqueado", text: $note, axis: .vertical)
                }
            }
            .navigationTitle(test.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        Compatibility().set(test.id, result: result, note: note)
                        EventLog.shared.record(.app, "Teste: \(test.title)", detail: result.title, ok: result != .fail)
                        saved()
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Ajustes

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var profile = Profile.load()
    @State private var configURL = ConfigService().url
    @State private var panelToken = ""
    @State private var configStatus: String?
    @State private var busy = false

    var body: some View {
        Form {
            Section("Painel") {
                TextField("Seu nome", text: $profile.name)
                TextField("Recado no painel", text: $profile.note, axis: .vertical)
                Toggle("Mostrar segundos no relógio", isOn: $profile.showSeconds)
            }
            Section {
                TextField("https://seu-painel.vercel.app/api/config", text: $configURL)
                    .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                Button(busy ? "Atualizando…" : "Salvar e atualizar") {
                    Task {
                        busy = true
                        ConfigService().setURL(configURL)
                        do {
                            try await model.refreshConfig()
                            configStatus = "Configuração recebida: \(model.config?.commands?.count ?? 0) comandos, \(model.config?.places?.count ?? 0) locais."
                        } catch {
                            configStatus = "Falha: \(HTTP.describe(error))"
                        }
                        busy = false
                    }
                }
                .disabled(busy || configURL.isEmpty)
                if model.config != nil {
                    Button("Remover configuração remota", role: .destructive) {
                        ConfigService().clear()
                        ConfigService().setURL("")
                        configURL = ""
                        model.reload()
                        configStatus = "Configuração removida."
                    }
                }
                if let configStatus { Text(configStatus).font(.footnote).foregroundStyle(.secondary) }
            } header: {
                Text("Configuração remota (opcional)")
            } footer: {
                Text("JSON público com locais, comandos e atalhos, publicado pelo painel na Vercel. Não coloque tokens nele.")
            }
            Section {
                SecureField(SecretStore.shared.read(SecretStore.panelTokenAccount) == nil ? "Token do painel" : "Token salvo · digite para trocar", text: $panelToken)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("Salvar token") {
                    SecretStore.shared.write(panelToken, for: SecretStore.panelTokenAccount)
                    panelToken = ""
                    EventLog.shared.record(.app, "Token do painel atualizado")
                }
                .disabled(panelToken.isEmpty)
            } header: {
                Text("Token do painel")
            } footer: {
                Text("Usado pelos comandos marcados com \"Token do painel\". Fica no Keychain e é compartilhado com os widgets pelo App Group.")
            }
            Section("Dados") {
                Button("Limpar histórico de estacionamento", role: .destructive) {
                    Parking().clearHistory()
                    model.reload()
                }
                Button("Limpar histórico do navegador", role: .destructive) { BrowserStore().clearHistory() }
            }
        }
        .navigationTitle("Ajustes")
        .onDisappear { model.saveProfile(profile) }
        .onChange(of: profile) { _, value in model.saveProfile(value) }
    }
}
