import SwiftUI
import WidgetKit

/// Estado do app. Os dados vivem no armazenamento compartilhado; o modelo
/// apenas os recarrega, porque a extensão de widgets também os altera.
@MainActor
@Observable
final class AppModel {
    var places: [Place] = Place.defaults
    var place: Place = .saoBernardo
    var report: WeatherReport?
    var loadingWeather = false
    var parkingStart: Date?
    var parkingHistory: [ParkingSession] = []
    var commands: [RemoteCommand] = []
    var runningCommand: String?
    var events: [LogEvent] = []
    var activity: [String: WidgetActivity] = [:]
    var config: DriveConfig?
    var profile = Profile()
    var liveActivityStatus: String?
    var widgetsRequestedAt: Date?

    let connectivity = Connectivity()
    let audio = AudioRoutes()
    let scenes = SceneMonitor()

    private var lastActivation = Date.distantPast

    init() {
        reload()
        EventLog.shared.record(.app, "App iniciado", detail: "App Group: \(SharedStore.shared.isShared ? "ativo" : "indisponível")")
    }

    /// Relê tudo do armazenamento compartilhado.
    func reload() {
        let book = PlaceBook()
        places = book.places
        place = book.selected
        let parking = Parking()
        parkingStart = parking.start
        parkingHistory = parking.history
        commands = CommandCenter().all
        events = EventLog.shared.events
        activity = Diagnostics().all
        config = ConfigService().current
        profile = Profile.load()
        if report?.place != place { report = WeatherService().cached(place) }
    }

    func becameActive() {
        reload()
        scenes.refresh()
        audio.refresh()
        // Evita repetir a consulta se o app voltar ao primeiro plano em menos de 2 minutos.
        guard Date().timeIntervalSince(lastActivation) > 120 else { return }
        lastActivation = Date()
        Task { await refreshWeather() }
        if !ConfigService().url.isEmpty { Task { try? await refreshConfig() } }
    }

    // MARK: Clima

    func select(_ newPlace: Place) {
        guard newPlace != place else { return }
        PlaceBook().select(newPlace)
        place = newPlace
        report = WeatherService().cached(newPlace)
        Task { await refreshWeather() }
    }

    func refreshWeather() async {
        let target = place
        loadingWeather = true
        let result = await WeatherService().load(target, source: .app)
        if place == target { report = result }
        loadingWeather = false
        events = EventLog.shared.events
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.weather)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.rotating)
    }

    // MARK: Estacionamento

    func toggleParking() async {
        let parking = Parking()
        let ended = parking.toggle()
        let status = await ParkingActivityController.sync(start: parking.start, placeName: place.name)
        liveActivityStatus = status
        EventLog.shared.record(.app, ended == nil ? "Estacionamento iniciado" : "Estacionamento encerrado",
                               detail: (ended.map { "\($0.minutes) min · " } ?? "") + "Live Activity: \(status)")
        reload()
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.parking)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.rotating)
    }

    // MARK: Comandos

    func run(_ command: RemoteCommand) async {
        runningCommand = command.id
        _ = await CommandCenter().run(command, source: .app)
        runningCommand = nil
        reload()
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.command)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.rotating)
    }

    func save(_ command: RemoteCommand, token: String?) {
        CommandCenter().upsert(command)
        if command.auth == .bearer, let token {
            SecretStore.shared.write(token, for: SecretStore.commandAccount(command.id))
        }
        reload()
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.command)
    }

    func delete(_ command: RemoteCommand) {
        CommandCenter().delete(id: command.id)
        reload()
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.command)
    }

    func isLocal(_ command: RemoteCommand) -> Bool { CommandCenter().local.contains { $0.id == command.id } }

    // MARK: Configuração e perfil

    func refreshConfig() async throws {
        let config = try await ConfigService().refresh(source: .app)
        self.config = config
        reload()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func saveProfile(_ profile: Profile) {
        profile.save()
        self.profile = profile
    }

    // MARK: Widgets

    func requestWidgetReload() {
        WidgetCenter.shared.reloadAllTimelines()
        widgetsRequestedAt = Date()
        EventLog.shared.record(.app, "Atualização dos widgets solicitada")
        events = EventLog.shared.events
    }

    /// Widgets instalados (Tela de Início, Bloqueio e, possivelmente, CarPlay).
    func installedWidgets() async -> [String] {
        await withCheckedContinuation { continuation in
            WidgetCenter.shared.getCurrentConfigurations { result in
                switch result {
                case .success(let infos):
                    continuation.resume(returning: infos.map { "\(WidgetKind.title($0.kind)) · \($0.family)" })
                case .failure(let error):
                    continuation.resume(returning: ["Erro: \(error.localizedDescription)"])
                }
            }
        }
    }
}
