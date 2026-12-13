import SwiftUI
import WidgetKit
import AppIntents

// Extension only. Keep the intent in the same process as its defaults.
struct SwitchPlace: AppIntent {
    static var title: LocalizedStringResource = "Alternar cidade"
    static var isDiscoverable: Bool { false }
    static var selected: Place {
        Place(rawValue: UserDefaults.standard.string(forKey: "place") ?? "") ?? .home
    }
    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(Self.selected.other.id, forKey: "place")
        return .result()
    }
}

struct ParkAction: AppIntent {
    static var title: LocalizedStringResource = "Iniciar ou encerrar estacionamento"
    static var isDiscoverable: Bool { false }
    func perform() async throws -> some IntentResult {
        Parking().toggle()
        return .result()
    }
}

struct SkyEntry: TimelineEntry {
    let date: Date
    let place: Place
    let report: Report
}

struct SkyProvider: TimelineProvider {
    func placeholder(in context: Context) -> SkyEntry {
        SkyEntry(date: .now, place: .home, report: Report(value: Reading(
            time: Int(Date().timeIntervalSince1970), temperature_2m: 24, weather_code: 2), offline: false))
    }
    func getSnapshot(in context: Context, completion: @escaping (SkyEntry) -> Void) {
        let place = SwitchPlace.selected
        completion(context.isPreview ? placeholder(in: context) :
            SkyEntry(date: .now, place: place, report: Report(value: Weather.cached(place), offline: true)))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<SkyEntry>) -> Void) {
        Task {
            let place = SwitchPlace.selected
            let report = await Weather.load(place)
            let entry = SkyEntry(date: .now, place: place, report: report)
            completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(report.offline ? 900 : 1800))))
        }
    }
}

struct SkyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DriveSky", provider: SkyProvider()) { entry in
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.place.id).font(.headline)
                if let r = entry.report.value {
                    HStack {
                        Text(r.degrees).font(.system(size: 34, weight: .semibold, design: .rounded))
                        Image(systemName: r.condition.icon).font(.title2).symbolRenderingMode(.multicolor)
                            .accessibilityLabel(r.condition.title)
                    }
                    HStack(spacing: 4) {
                        Text(entry.report.offline ? "Cache" : "Open-Meteo")
                        Text(r.date, style: .time)
                    }.font(.caption2).foregroundStyle(.secondary)
                } else {
                    Text("Sem dados").font(.title3)
                }
                Spacer(minLength: 0)
                Button(intent: SwitchPlace()) {
                    Label("Alternar", systemImage: "arrow.left.arrow.right").frame(maxWidth: .infinity, minHeight: 24)
                }.buttonStyle(.bordered).tint(.blue)
            }.lineLimit(1).minimumScaleFactor(0.65)
            .containerBackground(for: .widget) { Color.blue.opacity(0.08) }
        }
        .configurationDisplayName("Clima no trajeto")
        .description("Alterne entre São Bernardo e Alphaville. Dados Open-Meteo.")
        .supportedFamilies([.systemSmall])
    }
}

struct StopEntry: TimelineEntry {
    let date: Date
    let start: Date?
    let minutes: Int?
}
struct StopProvider: TimelineProvider {
    func placeholder(in context: Context) -> StopEntry { StopEntry(date: .now, start: nil, minutes: nil) }
    func current() -> StopEntry {
        let parking = Parking()
        return StopEntry(date: .now, start: parking.start, minutes: parking.lastMinutes)
    }
    func getSnapshot(in context: Context, completion: @escaping (StopEntry) -> Void) { completion(current()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<StopEntry>) -> Void) {
        completion(Timeline(entries: [current()], policy: .never))
    }
}

struct StopWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DriveStop", provider: StopProvider()) { entry in
            VStack(alignment: .leading, spacing: 6) {
                Label("Vaga", systemImage: "parkingsign.circle.fill").font(.headline)
                Spacer(minLength: 0)
                if let start = entry.start {
                    Text(start, style: .timer).font(.title.bold()).monospacedDigit()
                } else if let minutes = entry.minutes {
                    Text("Última parada").font(.caption)
                    Text("\(minutes) min").font(.title2.bold())
                } else {
                    Text("Tempo parado").font(.subheadline)
                }
                Spacer(minLength: 0)
                Button(intent: ParkAction()) {
                    Text(entry.start == nil ? "Iniciar" : "Encerrar").frame(maxWidth: .infinity, minHeight: 26)
                }.buttonStyle(.borderedProminent).tint(entry.start == nil ? Color.blue : Color.indigo)
            }.lineLimit(1).minimumScaleFactor(0.6)
            .containerBackground(for: .widget) { Color.indigo.opacity(0.08) }
        }
        .configurationDisplayName("Tempo na vaga")
        .description("Marque sua parada manualmente. O tempo é estimado.")
        .supportedFamilies([.systemSmall])
    }
}

@main struct DriveWidgets: WidgetBundle {
    var body: some Widget { SkyWidget(); StopWidget() }
}
