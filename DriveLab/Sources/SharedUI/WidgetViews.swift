import SwiftUI
import WidgetKit
import AppIntents

// Telas dos widgets. Ficam aqui, compiladas no app e na extensão, para que a
// aba Widgets do app mostre prévias reais e com botões funcionais.

struct WidgetHeader: View {
    let title: String
    let symbol: String
    var trailing: String? = nil
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbol).font(.caption.weight(.semibold)).foregroundStyle(DL.electric)
            Text(title.uppercased()).font(.caption2.weight(.bold)).tracking(0.9).lineLimit(1)
            Spacer(minLength: 0)
            if let trailing {
                Text(trailing).font(.caption2.weight(.medium)).foregroundStyle(.secondary).lineLimit(1)
            }
        }
    }
}

struct WidgetActionLabel: View {
    let title: String
    let symbol: String
    var body: some View {
        Label(title, systemImage: symbol)
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .frame(maxWidth: .infinity, minHeight: 22)
    }
}

// MARK: Clima

struct WeatherWidgetView: View {
    let report: WeatherReport

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetHeader(title: report.place.name, symbol: "location.fill")
            Spacer(minLength: 2)
            if let r = report.reading {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(r.degrees).font(.system(size: 42, weight: .light)).monospacedDigit()
                    Image(systemName: r.condition.symbol).font(.title3).symbolRenderingMode(.multicolor)
                        .accessibilityLabel(r.condition.title)
                }
                Text(r.condition.title).font(.caption.weight(.medium)).lineLimit(1)
                HStack(spacing: 3) {
                    Text(report.isFromCache ? "Cache" : "Atualizado")
                    Text(report.fetchedAt ?? r.date, style: .time)
                }
                .font(.caption2).foregroundStyle(report.isFromCache ? DL.caution : .secondary)
            } else {
                Text("Sem dados").font(.headline)
                Text(report.error ?? "Aguardando consulta").font(.caption2).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 4)
            Button(intent: SwitchPlaceIntent()) {
                WidgetActionLabel(title: "Alternar", symbol: "arrow.left.arrow.right")
            }
            .buttonStyle(.bordered).tint(DL.electric)
        }
        .minimumScaleFactor(0.7)
    }
}

// MARK: Estacionamento

struct ParkingWidgetView: View {
    let start: Date?
    let last: ParkingSession?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetHeader(title: "Vaga", symbol: "parkingsign.circle.fill",
                         trailing: start.map { "desde \($0.shortTime)" })
            Spacer(minLength: 2)
            if let start {
                Text(start, style: .timer)
                    .font(.system(size: 34, weight: .light)).monospacedDigit()
                    .contentTransition(.numericText())
                Text("Em andamento").font(.caption2).foregroundStyle(DL.positive)
            } else if let last {
                Text("\(last.minutes) min").font(.system(size: 34, weight: .light)).monospacedDigit()
                Text("Última parada · \(last.end.shortTime)").font(.caption2).foregroundStyle(.secondary)
            } else {
                Text("Livre").font(.system(size: 30, weight: .light))
                Text("Inicie ao estacionar").font(.caption2).foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Button(intent: ToggleParkingIntent()) {
                WidgetActionLabel(title: start == nil ? "Iniciar" : "Encerrar",
                                  symbol: start == nil ? "play.fill" : "stop.fill")
            }
            .buttonStyle(.borderedProminent).tint(start == nil ? DL.electric : DL.deepFill)
        }
        .minimumScaleFactor(0.7)
    }
}

// MARK: Comando

struct CommandWidgetView: View {
    let command: RemoteCommand
    let isOn: Bool
    let last: CommandResult?

    private var status: (String, Color) {
        guard let last else { return ("Nunca executado", .secondary) }
        return ("\(last.summary) · \(last.date.shortTime)", last.ok ? DL.positive : DL.negative)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetHeader(title: command.kind == .toggle ? (isOn ? "Ligado" : "Desligado") : "Comando",
                         symbol: "dot.radiowaves.right")
            Spacer(minLength: 2)
            Image(systemName: command.symbol)
                .font(.system(size: 26, weight: .regular))
                .foregroundStyle(command.kind == .toggle && isOn ? DL.electric : .primary)
            Text(command.title).font(.headline).lineLimit(2)
            Text(status.0).font(.caption2).foregroundStyle(status.1).lineLimit(1)
            Spacer(minLength: 4)
            Button(intent: RunCommandIntent(commandID: command.id)) {
                WidgetActionLabel(title: command.kind == .toggle ? (isOn ? "Desligar" : "Ligar") : "Executar",
                                  symbol: "bolt.fill")
            }
            .buttonStyle(.borderedProminent).tint(DL.electric)
        }
        .minimumScaleFactor(0.7)
    }
}

// MARK: Painel rotativo

struct RotatingSnapshot {
    var page: RotatingPage
    var date: Date
    var report: WeatherReport
    var parkingStart: Date?
    var lastParking: ParkingSession?
    var command: RemoteCommand?
    var commandResult: CommandResult?
    var lastEvent: LogEvent?
}

struct RotatingWidgetView: View {
    let snapshot: RotatingSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                WidgetHeader(title: snapshot.page.title, symbol: "square.stack.3d.up.fill")
                HStack(spacing: 3) {
                    ForEach(RotatingPage.allCases, id: \.rawValue) { page in
                        Circle().fill(page == snapshot.page ? DL.electric : Color.secondary.opacity(0.35))
                            .frame(width: 4, height: 4)
                    }
                }
            }
            Spacer(minLength: 2)
            content
            Spacer(minLength: 4)
            Button(intent: RotateIntent()) {
                WidgetActionLabel(title: "Próximo", symbol: "chevron.right")
            }
            .buttonStyle(.bordered).tint(DL.electric)
        }
        .minimumScaleFactor(0.7)
    }

    @ViewBuilder private var content: some View {
        switch snapshot.page {
        case .weather:
            if let r = snapshot.report.reading {
                Text(r.degrees).font(.system(size: 36, weight: .light)).monospacedDigit()
                Text("\(snapshot.report.place.name) · \(r.condition.title)").font(.caption2).lineLimit(1)
            } else {
                Text("Sem clima").font(.headline)
                Text(snapshot.report.place.name).font(.caption2).foregroundStyle(.secondary)
            }
        case .clock:
            Text(snapshot.date, style: .time).font(.system(size: 36, weight: .light)).monospacedDigit()
            Text(snapshot.date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
                .font(.caption2).lineLimit(1)
        case .parking:
            if let start = snapshot.parkingStart {
                Text(start, style: .timer).font(.system(size: 32, weight: .light)).monospacedDigit()
                Text("Na vaga desde \(start.shortTime)").font(.caption2).lineLimit(1)
            } else if let last = snapshot.lastParking {
                Text("\(last.minutes) min").font(.system(size: 32, weight: .light))
                Text("Última parada").font(.caption2).foregroundStyle(.secondary)
            } else {
                Text("Livre").font(.system(size: 30, weight: .light))
                Text("Sem parada registrada").font(.caption2).foregroundStyle(.secondary)
            }
        case .command:
            Text(snapshot.command?.title ?? "Sem comando").font(.headline).lineLimit(2)
            if let r = snapshot.commandResult {
                Text("\(r.summary) · \(r.date.shortTime)").font(.caption2)
                    .foregroundStyle(r.ok ? DL.positive : DL.negative).lineLimit(1)
            } else {
                Text("Nunca executado").font(.caption2).foregroundStyle(.secondary)
            }
        case .log:
            if let e = snapshot.lastEvent {
                Text(e.title).font(.subheadline.weight(.semibold)).lineLimit(2)
                Text("\(e.source.title) · \(e.date.shortTime)").font(.caption2)
                    .foregroundStyle(e.ok ? Color.secondary : DL.negative)
            } else {
                Text("Registro vazio").font(.headline)
            }
        }
    }
}

// MARK: Diagnóstico

struct ProbeWidgetView: View {
    let activity: WidgetActivity
    let shared: Bool
    let rendered: Date

    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    @Environment(\.colorScheme) private var scheme

    /// Descrição textual do modo de renderização (cor cheia, acento ou vibrante).
    private var mode: String {
        let raw = String(describing: renderingMode).lowercased()
        if raw.contains("full") { return "cor" }
        if raw.contains("accent") { return "acento" }
        if raw.contains("vibrant") { return "vibrante" }
        return raw
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            WidgetHeader(title: "Diagnóstico", symbol: "waveform.path.ecg")
            Spacer(minLength: 1)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(activity.tapCount)").font(.system(size: 30, weight: .light)).monospacedDigit()
                Text(activity.tapCount == 1 ? "toque" : "toques").font(.caption2).foregroundStyle(.secondary)
            }
            Text(activity.lastTap.map { "Último \($0.formatted(date: .omitted, time: .standard))" } ?? "Nenhum toque")
                .font(.caption2.weight(.medium)).monospacedDigit()
            Text("Render \(rendered.formatted(date: .omitted, time: .standard)) · #\(activity.timelineCount)")
                .font(.caption2).monospacedDigit().foregroundStyle(.secondary)
            Text("\(mode) · fundo \(showsBackground ? "sim" : "não") · \(scheme == .dark ? "escuro" : "claro") · \(shared ? "grupo" : "isolado")")
                .font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
            Spacer(minLength: 3)
            Button(intent: ProbeTapIntent()) {
                WidgetActionLabel(title: "Testar toque", symbol: "hand.tap.fill")
            }
            .buttonStyle(.borderedProminent).tint(DL.electric)
        }
        .minimumScaleFactor(0.65)
    }
}
