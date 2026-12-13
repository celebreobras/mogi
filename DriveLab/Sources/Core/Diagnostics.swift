import Foundation

/// Atividade registrada por cada widget: quando o sistema pediu a timeline e quando houve toque.
public struct WidgetActivity: Codable, Hashable, Sendable {
    public var kind: String
    public var timelineCount: Int
    public var lastTimeline: Date?
    public var tapCount: Int
    public var lastTap: Date?
    public var lastAction: String?

    public init(kind: String) {
        self.kind = kind
        timelineCount = 0
        tapCount = 0
    }
}

public struct Diagnostics: Sendable {
    public let store: SharedStore
    public init(store: SharedStore = .shared) { self.store = store }

    public var all: [String: WidgetActivity] { store.value([String: WidgetActivity].self, forKey: StoreKey.widgetActivity) ?? [:] }

    public func activity(_ kind: String) -> WidgetActivity { all[kind] ?? WidgetActivity(kind: kind) }

    private func update(_ kind: String, _ change: (inout WidgetActivity) -> Void) {
        var map = all
        var item = map[kind] ?? WidgetActivity(kind: kind)
        change(&item)
        map[kind] = item
        store.set(map, forKey: StoreKey.widgetActivity)
    }

    public func noteTimeline(_ kind: String, now: Date = Date()) {
        update(kind) { $0.timelineCount += 1; $0.lastTimeline = now }
    }

    public func noteTap(_ kind: String, action: String, now: Date = Date()) {
        update(kind) { $0.tapCount += 1; $0.lastTap = now; $0.lastAction = action }
    }

    public func reset() {
        store.remove(StoreKey.widgetActivity)
        store.remove(StoreKey.rotation)
    }

    /// Página atual do widget rotativo.
    public var rotation: Int { store.defaults.integer(forKey: StoreKey.rotation) }

    @discardableResult
    public func rotate(count: Int) -> Int {
        let next = (rotation + 1) % max(count, 1)
        store.defaults.set(next, forKey: StoreKey.rotation)
        return next
    }
}

/// Identificadores dos widgets (o "kind" do WidgetKit).
public enum WidgetKind {
    public static let weather = "DriveLab.Clima"
    public static let parking = "DriveLab.Vaga"
    public static let command = "DriveLab.Comando"
    public static let rotating = "DriveLab.Rotativo"
    public static let probe = "DriveLab.Diagnostico"
    public static let all = [weather, parking, command, rotating, probe]

    public static func title(_ kind: String) -> String {
        switch kind {
        case weather: "Clima no trajeto"
        case parking: "Tempo na vaga"
        case command: "Comando"
        case rotating: "Painel rotativo"
        case probe: "Diagnóstico"
        default: kind
        }
    }
}
