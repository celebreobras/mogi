import Foundation

public struct ParkingSession: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var start: Date
    public var end: Date

    public init(id: UUID = UUID(), start: Date, end: Date) {
        self.id = id
        self.start = start
        self.end = end
    }

    /// Minutos completos, arredondados para baixo.
    public var minutes: Int { max(0, Int(end.timeIntervalSince(start) / 60)) }
}

/// Cronômetro manual de estacionamento. Não paga, não avisa e não substitui comprovante.
public struct Parking: Sendable {
    public static let historyLimit = 30
    public let store: SharedStore
    public init(store: SharedStore = .shared) { self.store = store }

    public var start: Date? { store.value(Date.self, forKey: StoreKey.parkingStart) }
    public var history: [ParkingSession] { store.value([ParkingSession].self, forKey: StoreKey.parkingHistory) ?? [] }
    public var last: ParkingSession? { history.first }
    public var isRunning: Bool { start != nil }

    public func begin(now: Date = Date()) {
        guard start == nil else { return }
        store.set(now, forKey: StoreKey.parkingStart)
    }

    /// Encerra a sessão atual e a grava no histórico.
    @discardableResult
    public func finish(now: Date = Date()) -> ParkingSession? {
        guard let start else { return nil }
        let session = ParkingSession(start: start, end: max(now, start))
        var list = history
        list.insert(session, at: 0)
        if list.count > Self.historyLimit { list.removeLast(list.count - Self.historyLimit) }
        store.set(list, forKey: StoreKey.parkingHistory)
        store.remove(StoreKey.parkingStart)
        return session
    }

    /// Inicia se parado; encerra se em andamento. Retorna a sessão encerrada, se houver.
    @discardableResult
    public func toggle(now: Date = Date()) -> ParkingSession? {
        if isRunning { return finish(now: now) }
        begin(now: now)
        return nil
    }

    public func clearHistory() { store.remove(StoreKey.parkingHistory) }
}
