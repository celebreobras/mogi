import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Configuração opcional publicada pelo painel web (Vercel).
/// Nunca contém tokens: é um JSON público. Tokens ficam no Keychain do iPhone.
public struct DriveConfig: Codable, Equatable, Sendable {
    public var schema: Int
    public var title: String?
    public var greeting: String?
    public var note: String?
    public var places: [Place]?
    public var commands: [RemoteCommand]?
    public var sites: [Site]?
    public var updatedAt: String?

    public init(schema: Int = 1, title: String? = nil, greeting: String? = nil, note: String? = nil,
                places: [Place]? = nil, commands: [RemoteCommand]? = nil, sites: [Site]? = nil, updatedAt: String? = nil) {
        self.schema = schema
        self.title = title
        self.greeting = greeting
        self.note = note
        self.places = places
        self.commands = commands
        self.sites = sites
        self.updatedAt = updatedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schema = try c.decodeIfPresent(Int.self, forKey: .schema) ?? 1
        title = try c.decodeIfPresent(String.self, forKey: .title)
        greeting = try c.decodeIfPresent(String.self, forKey: .greeting)
        note = try c.decodeIfPresent(String.self, forKey: .note)
        places = try c.decodeIfPresent([Place].self, forKey: .places)
        commands = try c.decodeIfPresent([RemoteCommand].self, forKey: .commands)
        sites = try c.decodeIfPresent([Site].self, forKey: .sites)
        updatedAt = try c.decodeIfPresent(String.self, forKey: .updatedAt)
    }
}

public struct ConfigService: Sendable {
    public let store: SharedStore
    public let log: EventLog?
    public let transport: HTTPTransport

    public init(store: SharedStore = .shared, log: EventLog? = .shared, transport: @escaping HTTPTransport = HTTP.live) {
        self.store = store
        self.log = log
        self.transport = transport
    }

    /// Endereço definido no app; se vazio, o valor de compilação `DRIVE_CONFIG_URL`.
    public var url: String {
        if let saved = store.defaults.string(forKey: StoreKey.configURL), !saved.isEmpty { return saved }
        let built = Bundle.main.object(forInfoDictionaryKey: "DriveLabConfigURL") as? String ?? ""
        return built.contains("$(") ? "" : built
    }

    public func setURL(_ value: String) {
        store.defaults.set(value.trimmingCharacters(in: .whitespacesAndNewlines), forKey: StoreKey.configURL)
    }

    public var current: DriveConfig? { store.value(DriveConfig.self, forKey: StoreKey.config) }

    public static func decode(_ data: Data) throws -> DriveConfig {
        let config = try JSONDecoder().decode(DriveConfig.self, from: data)
        guard config.schema == 1 else { throw URLError(.cannotParseResponse) }
        return config
    }

    @discardableResult
    public func refresh(source: LogEvent.Source) async throws -> DriveConfig {
        guard let target = URL(string: url), HTTP.isAllowed(target) else { throw URLError(.badURL) }
        let request = URLRequest(url: target, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        let result = try await HTTP.send(request, label: "Configuração remota", source: source, log: log, transport: transport)
        guard result.ok else { throw URLError(.badServerResponse) }
        let config = try Self.decode(result.data)
        store.set(config, forKey: StoreKey.config)
        return config
    }

    public func clear() { store.remove(StoreKey.config) }
}

/// Perfil local para personalizar o Dashboard.
public struct Profile: Codable, Equatable, Sendable {
    public var name: String
    public var note: String
    public var showSeconds: Bool

    public init(name: String = "", note: String = "", showSeconds: Bool = false) {
        self.name = name
        self.note = note
        self.showSeconds = showSeconds
    }

    public static func load(_ store: SharedStore = .shared) -> Profile { store.value(Profile.self, forKey: StoreKey.profile) ?? Profile() }
    public func save(_ store: SharedStore = .shared) { store.set(self, forKey: StoreKey.profile) }

    /// "Bom dia", "Boa tarde" ou "Boa noite" conforme a hora local.
    public static func greeting(at date: Date, calendar: Calendar = .current) -> String {
        switch calendar.component(.hour, from: date) {
        case 5..<12: "Bom dia"
        case 12..<18: "Boa tarde"
        default: "Boa noite"
        }
    }
}
