import SwiftUI
import WidgetKit
import ActivityKit
import AppIntents

@main
struct DriveWidgetsBundle: WidgetBundle {
    var body: some Widget {
        WeatherWidget()
        ParkingWidget()
        CommandWidget()
        RotatingWidget()
        ProbeWidget()
        ParkingLiveActivity()
    }
}

/// Fundo padrão. No CarPlay o sistema remove o fundo e usa cor cheia.
private struct WidgetCanvas: View {
    var body: some View {
        LinearGradient(colors: [DL.surface, DL.canvas], startPoint: .top, endPoint: .bottom)
    }
}

// MARK: - Clima

struct WeatherEntry: TimelineEntry {
    let date: Date
    let report: WeatherReport
}

struct WeatherProvider: TimelineProvider {
    func placeholder(in context: Context) -> WeatherEntry {
        WeatherEntry(date: .now, report: WeatherReport(
            place: .saoBernardo,
            reading: WeatherReading(time: Int(Date().timeIntervalSince1970), temperature: 24, code: 2),
            fetchedAt: .now, isFromCache: false))
    }

    func getSnapshot(in context: Context, completion: @escaping (WeatherEntry) -> Void) {
        if context.isPreview { return completion(placeholder(in: context)) }
        completion(WeatherEntry(date: .now, report: WeatherService().cached(PlaceBook().selected)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WeatherEntry>) -> Void) {
        Task {
            Diagnostics().noteTimeline(WidgetKind.weather)
            let report = await WeatherService().load(PlaceBook().selected, source: .widget)
            // 30 min com sucesso, 15 min após falha. O sistema decide o momento real.
            let next = Date().addingTimeInterval(report.isFromCache ? 15 * 60 : 30 * 60)
            completion(Timeline(entries: [WeatherEntry(date: .now, report: report)], policy: .after(next)))
        }
    }
}

struct WeatherWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKind.weather, provider: WeatherProvider()) { entry in
            WeatherWidgetView(report: entry.report)
                .containerBackground(for: .widget) { WidgetCanvas() }
        }
        .configurationDisplayName("Clima no trajeto")
        .description("Temperatura e condição do local selecionado. Toque em Alternar para trocar.")
        .supportedFamilies([.systemSmall])
    }
}

// MARK: - Estacionamento

struct ParkingEntry: TimelineEntry {
    let date: Date
    let start: Date?
    let last: ParkingSession?
}

struct ParkingProvider: TimelineProvider {
    func current() -> ParkingEntry {
        let parking = Parking()
        return ParkingEntry(date: .now, start: parking.start, last: parking.last)
    }

    func placeholder(in context: Context) -> ParkingEntry { ParkingEntry(date: .now, start: nil, last: nil) }

    func getSnapshot(in context: Context, completion: @escaping (ParkingEntry) -> Void) { completion(current()) }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ParkingEntry>) -> Void) {
        Diagnostics().noteTimeline(WidgetKind.parking)
        // O cronômetro é desenhado pelo sistema (Text com estilo .timer); não há o que agendar.
        completion(Timeline(entries: [current()], policy: .never))
    }
}

struct ParkingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKind.parking, provider: ParkingProvider()) { entry in
            ParkingWidgetView(start: entry.start, last: entry.last)
                .containerBackground(for: .widget) { WidgetCanvas() }
        }
        .configurationDisplayName("Tempo na vaga")
        .description("Marque o início e o fim da parada. O tempo é estimado pelo relógio do iPhone.")
        .supportedFamilies([.systemSmall])
    }
}

// MARK: - Comando

struct CommandEntry: TimelineEntry {
    let date: Date
    let command: RemoteCommand
    let isOn: Bool
    let last: CommandResult?
}

struct CommandProvider: AppIntentTimelineProvider {
    func entry(for configuration: SelectCommandIntent) -> CommandEntry {
        let center = CommandCenter()
        let command = configuration.command.flatMap { center.command(id: $0.id) } ?? center.all[0]
        return CommandEntry(date: .now, command: command, isOn: center.isOn(command.id), last: center.lastResult(command.id))
    }

    func placeholder(in context: Context) -> CommandEntry {
        CommandEntry(date: .now, command: .demo, isOn: false, last: nil)
    }

    func snapshot(for configuration: SelectCommandIntent, in context: Context) async -> CommandEntry {
        context.isPreview ? placeholder(in: context) : entry(for: configuration)
    }

    func timeline(for configuration: SelectCommandIntent, in context: Context) async -> Timeline<CommandEntry> {
        Diagnostics().noteTimeline(WidgetKind.command)
        return Timeline(entries: [entry(for: configuration)], policy: .never)
    }
}

struct CommandWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetKind.command, intent: SelectCommandIntent.self, provider: CommandProvider()) { entry in
            CommandWidgetView(command: entry.command, isOn: entry.isOn, last: entry.last)
                .containerBackground(for: .widget) { WidgetCanvas() }
        }
        .configurationDisplayName("Comando")
        .description("Dispara um webhook ou automação. Edite o widget no iPhone para escolher o comando.")
        .supportedFamilies([.systemSmall])
    }
}

// MARK: - Painel rotativo

struct RotatingEntry: TimelineEntry {
    let date: Date
    let snapshot: RotatingSnapshot
}

struct RotatingProvider: TimelineProvider {
    func snapshot(at date: Date) -> RotatingSnapshot {
        let parking = Parking()
        let center = CommandCenter()
        let command = center.all.first
        return RotatingSnapshot(
            page: RotatingPage(rawValue: Diagnostics().rotation) ?? .weather,
            date: date,
            report: WeatherService().cached(PlaceBook().selected),
            parkingStart: parking.start,
            lastParking: parking.last,
            command: command,
            commandResult: command.flatMap { center.lastResult($0.id) },
            lastEvent: EventLog.shared.events.first)
    }

    func placeholder(in context: Context) -> RotatingEntry {
        RotatingEntry(date: .now, snapshot: RotatingSnapshot(
            page: .clock, date: .now, report: WeatherReport(place: .saoBernardo, reading: nil, fetchedAt: nil, isFromCache: true)))
    }

    func getSnapshot(in context: Context, completion: @escaping (RotatingEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : RotatingEntry(date: .now, snapshot: snapshot(at: .now)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<RotatingEntry>) -> Void) {
        Diagnostics().noteTimeline(WidgetKind.rotating)
        let entry = RotatingEntry(date: .now, snapshot: snapshot(at: .now))
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(30 * 60))))
    }
}

struct RotatingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKind.rotating, provider: RotatingProvider()) { entry in
            RotatingWidgetView(snapshot: entry.snapshot)
                .containerBackground(for: .widget) { WidgetCanvas() }
        }
        .configurationDisplayName("Painel rotativo")
        .description("Clima, hora, vaga, último comando e registro em um só widget.")
        .supportedFamilies([.systemSmall])
    }
}

// MARK: - Diagnóstico

struct ProbeEntry: TimelineEntry {
    let date: Date
    let activity: WidgetActivity
    let shared: Bool
}

struct ProbeProvider: TimelineProvider {
    func current() -> ProbeEntry {
        ProbeEntry(date: .now, activity: Diagnostics().activity(WidgetKind.probe), shared: SharedStore.shared.isShared)
    }

    func placeholder(in context: Context) -> ProbeEntry {
        ProbeEntry(date: .now, activity: WidgetActivity(kind: WidgetKind.probe), shared: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (ProbeEntry) -> Void) { completion(current()) }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ProbeEntry>) -> Void) {
        Diagnostics().noteTimeline(WidgetKind.probe)
        EventLog.shared.record(.widget, "Timeline do Diagnóstico", detail: "família \(context.family)")
        completion(Timeline(entries: [current()], policy: .never))
    }
}

struct ProbeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKind.probe, provider: ProbeProvider()) { entry in
            ProbeWidgetView(activity: entry.activity, shared: entry.shared, rendered: entry.date)
                .containerBackground(for: .widget) { WidgetCanvas() }
        }
        .configurationDisplayName("Diagnóstico")
        .description("Conta toques e mostra como o sistema exibe o widget. Use para testar a central.")
        .supportedFamilies([.systemSmall])
    }
}

// MARK: - Live Activity do estacionamento

struct ParkingLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ParkingActivityAttributes.self) { context in
            ParkingActivityView(start: context.state.start, place: context.attributes.placeName)
                .padding(16)
                .activityBackgroundTint(DL.surface)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Vaga", systemImage: "parkingsign.circle.fill").font(.caption.weight(.semibold))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.start, style: .timer).monospacedDigit().font(.title3.weight(.light))
                        .frame(maxWidth: 90)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("Desde \(context.state.start.shortTime) · \(context.attributes.placeName)")
                        .font(.caption).foregroundStyle(.secondary)
                }
            } compactLeading: {
                Image(systemName: "parkingsign.circle.fill").foregroundStyle(DL.electric)
            } compactTrailing: {
                Text(context.state.start, style: .timer).monospacedDigit().frame(maxWidth: 52)
            } minimal: {
                Image(systemName: "parkingsign.circle.fill").foregroundStyle(DL.electric)
            }
        }
        // Família .small: usada no Smart Stack do Apple Watch e no Dashboard do CarPlay.
        .supplementalActivityFamilies([.small])
    }
}

struct ParkingActivityView: View {
    let start: Date
    let place: String
    @Environment(\.activityFamily) private var family

    var body: some View {
        if family == .small {
            VStack(alignment: .leading, spacing: 2) {
                Label("Vaga", systemImage: "parkingsign.circle.fill").font(.caption.weight(.semibold))
                Text(start, style: .timer).font(.title2.weight(.light)).monospacedDigit()
            }
        } else {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Eyebrow("Tempo na vaga")
                    Text(start, style: .timer).font(.system(size: 34, weight: .light)).monospacedDigit()
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("Desde \(start.shortTime)").font(.subheadline.weight(.medium))
                    Text(place).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }
}
