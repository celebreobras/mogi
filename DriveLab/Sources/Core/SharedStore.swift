import Foundation

/// Armazenamento compartilhado entre o app e a extensão de widgets.
///
/// Quando o App Group está assinado (conta gratuita permite), app e widgets
/// leem e gravam no mesmo `UserDefaults`. Sem o App Group, cada processo usa
/// o próprio armazenamento e o Laboratório avisa que o histórico do widget
/// não ficará visível no app.
public final class SharedStore: @unchecked Sendable {
    public static let shared = SharedStore(candidates: SharedStore.configuredGroupIDs)

    public let defaults: UserDefaults
    public let groupID: String?
    public let isShared: Bool

    /// Usa o primeiro App Group com contêiner acessível (ou seja, assinado no app).
    public init(candidates: [String]) {
        if let id = candidates.first(where: SharedStore.hasContainer), let suite = UserDefaults(suiteName: id) {
            defaults = suite
            groupID = id
            isShared = true
        } else {
            defaults = .standard
            groupID = candidates.first
            isShared = false
        }
    }

    /// Usado nos testes: armazenamento isolado, sem App Group.
    public init(defaults: UserDefaults) {
        self.defaults = defaults
        groupID = nil
        isShared = false
    }

    /// Grupo definido no Info.plist (`DriveLabAppGroup = group.$(LAB_ID)`), seguido dos grupos
    /// renomeados que AltStore/SideStore registram em `ALTAppGroups` ao reassinar o app.
    public static var configuredGroupIDs: [String] {
        let info = Bundle.main.infoDictionary ?? [:]
        var ids: [String] = []
        if let main = info["DriveLabAppGroup"] as? String { ids.append(main) }
        if let alt = info["ALTAppGroups"] as? [String] { ids += alt }
        return ids.filter { !$0.isEmpty && !$0.contains("$(") }
    }

    static func hasContainer(_ id: String) -> Bool {
        #if os(iOS) || os(macOS) || os(watchOS) || os(tvOS) || os(visionOS)
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) != nil
        #else
        return false
        #endif
    }

    public func value<T: Decodable>(_ type: T.Type, forKey key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? Self.decoder.decode(T.self, from: data)
    }

    public func set<T: Encodable>(_ value: T?, forKey key: String) {
        guard let value, let data = try? Self.encoder.encode(value) else {
            defaults.removeObject(forKey: key)
            return
        }
        defaults.set(data, forKey: key)
    }

    public func remove(_ key: String) { defaults.removeObject(forKey: key) }

    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .secondsSince1970
        return e
    }()
    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .secondsSince1970
        return d
    }()
}

/// Chaves usadas no armazenamento. Mudar o sufixo `v1` descarta dados antigos.
public enum StoreKey {
    public static let log = "drivelab.log.v1"
    public static let place = "drivelab.place.v1"
    public static let parkingStart = "drivelab.parking.start.v1"
    public static let parkingHistory = "drivelab.parking.history.v1"
    public static let commands = "drivelab.commands.v1"
    public static let commandResults = "drivelab.commands.results.v1"
    public static let commandStates = "drivelab.commands.states.v1"
    public static let config = "drivelab.config.v1"
    public static let configURL = "drivelab.config.url.v1"
    public static let widgetActivity = "drivelab.widgets.activity.v1"
    public static let rotation = "drivelab.widgets.rotation.v1"
    public static let compat = "drivelab.compat.v1"
    public static let favorites = "drivelab.browser.favorites.v1"
    public static let history = "drivelab.browser.history.v1"
    public static let profile = "drivelab.profile.v1"
    public static func weather(_ placeID: String) -> String { "drivelab.weather.\(placeID).v1" }
}
