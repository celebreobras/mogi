import Foundation

/// Um evento do registro técnico exibido no Laboratório.
public struct LogEvent: Codable, Identifiable, Hashable, Sendable {
    public enum Source: String, Codable, CaseIterable, Sendable {
        case app, widget, intent, network, media, system

        public var title: String {
            switch self {
            case .app: "App"
            case .widget: "Widget"
            case .intent: "Ação"
            case .network: "Rede"
            case .media: "Mídia"
            case .system: "Sistema"
            }
        }
    }

    public var id: UUID
    public var date: Date
    public var source: Source
    public var title: String
    public var detail: String
    public var ok: Bool
    public var durationMs: Int?

    public init(id: UUID = UUID(), date: Date = Date(), source: Source, title: String,
                detail: String = "", ok: Bool = true, durationMs: Int? = nil) {
        self.id = id
        self.date = date
        self.source = source
        self.title = title
        self.detail = detail
        self.ok = ok
        self.durationMs = durationMs
    }
}

/// Registro circular com os eventos mais recentes primeiro.
///
/// App e widget gravam no mesmo registro quando há App Group. A gravação é
/// "ler, alterar, gravar": duas gravações no mesmo instante podem perder um
/// evento, o que é aceitável para um registro de diagnóstico.
public struct EventLog: Sendable {
    public static let shared = EventLog(store: .shared)
    public static let limit = 300

    public let store: SharedStore
    public init(store: SharedStore) { self.store = store }

    public var events: [LogEvent] { store.value([LogEvent].self, forKey: StoreKey.log) ?? [] }

    public func append(_ event: LogEvent) {
        var list = events
        list.insert(event, at: 0)
        if list.count > Self.limit { list.removeLast(list.count - Self.limit) }
        store.set(list, forKey: StoreKey.log)
    }

    public func record(_ source: LogEvent.Source, _ title: String, detail: String = "",
                       ok: Bool = true, durationMs: Int? = nil, date: Date = Date()) {
        append(LogEvent(date: date, source: source, title: title, detail: detail, ok: ok, durationMs: durationMs))
    }

    public func clear() { store.remove(StoreKey.log) }

    /// Texto simples para compartilhar o registro.
    public func export() -> String {
        let f = ISO8601DateFormatter()
        return events.reversed().map { e in
            let ms = e.durationMs.map { " \($0)ms" } ?? ""
            return "\(f.string(from: e.date)) [\(e.source.rawValue)] \(e.ok ? "OK" : "FALHA")\(ms) \(e.title) \(e.detail)"
        }.joined(separator: "\n")
    }
}
