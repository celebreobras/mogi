import SwiftUI

struct DashboardView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    ClockHeader(profile: model.profile, greeting: model.config?.greeting)
                    WeatherHero()
                    StatusStrip()
                    ParkingRow()
                    if !model.commands.isEmpty { QuickCommands() }
                    if let note = noteText { NoteView(text: note) }
                    Link(destination: URL(string: "https://open-meteo.com/")!) {
                        Text("Dados meteorológicos: Open-Meteo · CC BY 4.0").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .background(DL.canvas)
            .refreshable { await model.refreshWeather() }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var noteText: String? {
        let local = model.profile.note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !local.isEmpty { return local }
        return model.config?.note
    }
}

private struct ClockHeader: View {
    let profile: Profile
    let greeting: String?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(alignment: .leading, spacing: 6) {
                Eyebrow(context.date.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .padding(.top, 12)
                Text(greetingLine(context.date))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(DL.deep)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(context.date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)))
                        .font(.system(size: 86, weight: .thin))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    if profile.showSeconds {
                        Text(context.date.formatted(.dateTime.second(.twoDigits)))
                            .font(.system(size: 28, weight: .light))
                            .monospacedDigit()
                            .foregroundStyle(DL.electric)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .animation(.smooth, value: context.date)
            }
        }
    }

    private func greetingLine(_ date: Date) -> String {
        if let greeting, !greeting.isEmpty { return greeting }
        let base = Profile.greeting(at: date)
        let name = profile.name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? base : "\(base), \(name)"
    }
}

private struct WeatherHero: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Menu {
                    ForEach(model.places) { place in
                        Button { model.select(place) } label: {
                            if place == model.place { Label(place.name, systemImage: "checkmark") } else { Text(place.name) }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "location.fill").font(.caption)
                        Text(model.place.name).font(.subheadline.weight(.semibold))
                        Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                    }
                    .foregroundStyle(.white)
                }
                Spacer()
                Button {
                    Task { await model.refreshWeather() }
                } label: {
                    if model.loadingWeather {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "arrow.clockwise").font(.subheadline.weight(.semibold))
                    }
                }
                .foregroundStyle(.white)
                .disabled(model.loadingWeather)
                .accessibilityLabel("Atualizar clima")
            }

            if let r = model.report?.reading {
                HStack(alignment: .center) {
                    Text(r.degrees)
                        .font(.system(size: 72, weight: .thin))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Spacer()
                    VStack(alignment: .trailing, spacing: 6) {
                        Image(systemName: r.condition.symbol)
                            .font(.system(size: 34))
                            .symbolRenderingMode(.hierarchical)
                        Text(r.condition.title).font(.subheadline.weight(.medium))
                    }
                }
                .foregroundStyle(.white)

                HStack(spacing: 0) {
                    HeroMetric(label: "Sensação", value: r.apparent.map { WeatherReading.degrees($0) } ?? "—")
                    HeroMetric(label: "Umidade", value: r.humidity.map { "\(Int($0))%" } ?? "—")
                    HeroMetric(label: "Vento", value: r.wind.map { "\(Int($0.rounded())) km/h" } ?? "—")
                    HeroMetric(label: "Mín · Máx", value: minMax(r))
                }
                Text(footer)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.7))
            } else {
                Text(model.loadingWeather ? "Consultando clima…" : (model.report?.error ?? "Dados indisponíveis"))
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
            }
        }
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(DL.deepFill)
                .overlay(alignment: .topTrailing) {
                    Circle().fill(DL.electric.opacity(0.35)).frame(width: 180).blur(radius: 60).offset(x: 40, y: -60)
                }
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        )
        .animation(.smooth, value: model.report)
    }

    private func minMax(_ r: WeatherReading) -> String {
        guard let low = r.low, let high = r.high else { return "—" }
        return "\(WeatherReading.degrees(low)) · \(WeatherReading.degrees(high))"
    }

    private var footer: String {
        guard let report = model.report, let r = report.reading else { return "" }
        let when = (report.fetchedAt ?? r.date).formatted(date: .abbreviated, time: .shortened)
        let origin = report.isFromCache ? "Em cache desde \(when)" : "Atualizado \(when)"
        return "\(origin) · Estimativa do modelo às \(r.date.shortTime)"
    }
}

private struct HeroMetric: View {
    let label: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label.uppercased()).font(.system(size: 9, weight: .semibold)).tracking(0.9).foregroundStyle(.white.opacity(0.6))
            Text(value).font(.footnote.weight(.medium)).monospacedDigit().foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct StatusStrip: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            StatusItem(title: "Conexão", value: model.connectivity.summary,
                       color: model.connectivity.online ? DL.positive : DL.negative)
            StatusItem(title: "Áudio", value: model.audio.outputs.first?.kind ?? "—",
                       color: model.audio.isCarAudio ? DL.electric : .secondary)
            StatusItem(title: "Widgets", value: lastWidget,
                       color: SharedStore.shared.isShared ? DL.positive : DL.caution)
        }
    }

    private var lastWidget: String {
        let dates = model.activity.values.flatMap { item in [item.lastTimeline, item.lastTap] }.compactMap { $0 }
        guard let last = dates.max() else { return SharedStore.shared.isShared ? "Sem atividade" : "Sem App Group" }
        return last.relativeShort
    }
}

private struct StatusItem: View {
    let title: String
    let value: String
    let color: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                StatusDot(color: color)
                Eyebrow(title)
            }
            Text(value).font(.footnote.weight(.medium)).lineLimit(2).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ParkingRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Surface {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Eyebrow("Tempo na vaga")
                    if let start = model.parkingStart {
                        Text(start, style: .timer).font(.system(size: 30, weight: .light)).monospacedDigit()
                        Text("Desde \(start.shortTime)").font(.caption).foregroundStyle(.secondary)
                    } else if let last = model.parkingHistory.first {
                        Text("\(last.minutes) min").font(.system(size: 30, weight: .light)).monospacedDigit()
                        Text("Última parada · \(last.end.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text("Livre").font(.system(size: 30, weight: .light))
                        Text("Inicie ao estacionar").font(.caption).foregroundStyle(.secondary)
                    }
                    if let status = model.liveActivityStatus {
                        Text("Live Activity: \(status)").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button {
                    Task { await model.toggleParking() }
                } label: {
                    Label(model.parkingStart == nil ? "Iniciar" : "Encerrar",
                          systemImage: model.parkingStart == nil ? "play.fill" : "stop.fill")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.glassProminent)
                .tint(model.parkingStart == nil ? DL.electric : DL.deepFill)
            }
        }
    }
}

private struct QuickCommands: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow("Comandos")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(model.commands) { command in
                        let last = CommandCenter().lastResult(command.id)
                        Button {
                            Task { await model.run(command) }
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Image(systemName: command.symbol).font(.title3)
                                    Spacer()
                                    if model.runningCommand == command.id {
                                        ProgressView()
                                    } else if let last {
                                        StatusDot(color: last.ok ? DL.positive : DL.negative)
                                    }
                                }
                                Text(command.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                                Text(last?.summary ?? "Toque para executar").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                            }
                            .frame(width: 150, alignment: .leading)
                            .padding(14)
                            .background(DL.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(DL.hairline, lineWidth: 0.5))
                        }
                        .buttonStyle(.plain)
                        .disabled(model.runningCommand != nil)
                    }
                }
            }
            .scrollClipDisabled()
        }
    }
}

private struct NoteView: View {
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Rectangle().fill(DL.electric).frame(width: 2)
            Text(text).font(.subheadline).foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
