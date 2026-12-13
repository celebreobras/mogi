import AppIntents
import WidgetKit
import Foundation

// Intents compilados no app e na extensão. Botões de widget executam na
// extensão; `ToggleParkingIntent` é um LiveActivityIntent e o sistema o executa
// no processo do app, o que permite iniciar a Live Activity. O registro anota
// o processo usado, para confirmar esse comportamento no aparelho.

struct SwitchPlaceIntent: AppIntent {
    static let title: LocalizedStringResource = "Alternar cidade"
    static var isDiscoverable: Bool { false }

    func perform() async throws -> some IntentResult {
        let place = PlaceBook().advance()
        Diagnostics().noteTap(WidgetKind.weather, action: "Alternar")
        EventLog.shared.record(.intent, "Alternar cidade", detail: "\(place.name) · processo: \(Runtime.process)")
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.rotating)
        return .result()
    }
}

struct ToggleParkingIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Iniciar ou encerrar estacionamento"
    static var isDiscoverable: Bool { false }

    func perform() async throws -> some IntentResult {
        let parking = Parking()
        let ended = parking.toggle()
        let action = ended == nil ? "Iniciar" : "Encerrar"
        Diagnostics().noteTap(WidgetKind.parking, action: action)
        let live = await ParkingActivityController.sync(start: parking.start, placeName: PlaceBook().selected.name)
        let detail = ended.map { "\($0.minutes) min" } ?? "início"
        EventLog.shared.record(.intent, "Estacionamento · \(action)",
                               detail: "\(detail) · Live Activity: \(live) · processo: \(Runtime.process)")
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.parking)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.rotating)
        return .result()
    }
}

struct RunCommandIntent: AppIntent {
    static let title: LocalizedStringResource = "Executar comando"
    static var isDiscoverable: Bool { false }

    @Parameter(title: "Comando") var commandID: String

    init() {}
    init(commandID: String) { self.commandID = commandID }

    func perform() async throws -> some IntentResult {
        let center = CommandCenter()
        guard let command = center.command(id: commandID) else {
            EventLog.shared.record(.intent, "Comando não encontrado", detail: commandID, ok: false)
            return .result()
        }
        Diagnostics().noteTap(WidgetKind.command, action: command.title)
        let result = await center.run(command, source: .intent)
        EventLog.shared.record(.intent, "Comando · \(command.title)",
                               detail: "\(result.summary) · processo: \(Runtime.process)", ok: result.ok,
                               durationMs: result.durationMs)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.rotating)
        return .result()
    }
}

struct ProbeTapIntent: AppIntent {
    static let title: LocalizedStringResource = "Testar toque"
    static var isDiscoverable: Bool { false }

    func perform() async throws -> some IntentResult {
        Diagnostics().noteTap(WidgetKind.probe, action: "Testar")
        EventLog.shared.record(.intent, "Toque de diagnóstico", detail: "processo: \(Runtime.process)")
        return .result()
    }
}

struct RotateIntent: AppIntent {
    static let title: LocalizedStringResource = "Próxima informação"
    static var isDiscoverable: Bool { false }

    func perform() async throws -> some IntentResult {
        let page = Diagnostics().rotate(count: RotatingPage.allCases.count)
        Diagnostics().noteTap(WidgetKind.rotating, action: "Próximo")
        EventLog.shared.record(.intent, "Painel rotativo", detail: "página \(page + 1) · processo: \(Runtime.process)")
        return .result()
    }
}

/// Páginas do widget rotativo.
enum RotatingPage: Int, CaseIterable {
    case weather, clock, parking, command, log

    var title: String {
        switch self {
        case .weather: "Clima"
        case .clock: "Hora"
        case .parking: "Vaga"
        case .command: "Comando"
        case .log: "Registro"
        }
    }
}

// MARK: - Configuração do widget Comando

struct CommandEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Comando"
    static let defaultQuery = CommandQuery()

    var id: String
    var title: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(title)") }

    init(_ command: RemoteCommand) {
        id = command.id
        title = command.title
    }
}

struct CommandQuery: EntityQuery {
    func entities(for identifiers: [CommandEntity.ID]) async throws -> [CommandEntity] {
        CommandCenter().all.filter { identifiers.contains($0.id) }.map(CommandEntity.init)
    }

    func suggestedEntities() async throws -> [CommandEntity] {
        CommandCenter().all.map(CommandEntity.init)
    }

    func defaultResult() async -> CommandEntity? {
        CommandCenter().all.first.map(CommandEntity.init)
    }
}

struct SelectCommandIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Escolher comando"

    @Parameter(title: "Comando") var command: CommandEntity?

    init() {}
}
