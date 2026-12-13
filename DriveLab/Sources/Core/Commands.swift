import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Um comando HTTP disparado por botão: webhook, automação residencial ou API própria.
public struct RemoteCommand: Codable, Identifiable, Hashable, Sendable {
    public enum Method: String, Codable, CaseIterable, Sendable { case GET, POST, PUT, PATCH, DELETE }

    /// `action` dispara uma vez. `toggle` alterna entre ligado e desligado.
    public enum Kind: String, Codable, CaseIterable, Sendable { case action, toggle }

    /// `bearer`: token próprio do comando. `panel`: token do painel Drive Lab (Vercel).
    public enum Auth: String, Codable, CaseIterable, Sendable { case none, bearer, panel }

    public var id: String
    public var title: String
    public var symbol: String
    public var method: Method
    public var url: String
    public var body: String?
    public var kind: Kind
    public var offURL: String?
    public var offBody: String?
    public var auth: Auth
    public var headers: [String: String]

    public init(id: String = UUID().uuidString, title: String, symbol: String = "bolt.fill",
                method: Method = .POST, url: String, body: String? = nil, kind: Kind = .action,
                offURL: String? = nil, offBody: String? = nil, auth: Auth = .none, headers: [String: String] = [:]) {
        self.id = id
        self.title = title
        self.symbol = symbol
        self.method = method
        self.url = url
        self.body = body
        self.kind = kind
        self.offURL = offURL
        self.offBody = offBody
        self.auth = auth
        self.headers = headers
    }

    // Decodificação tolerante: a configuração remota pode omitir campos.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        url = try c.decode(String.self, forKey: .url)
        symbol = try c.decodeIfPresent(String.self, forKey: .symbol) ?? "bolt.fill"
        method = try c.decodeIfPresent(Method.self, forKey: .method) ?? .POST
        body = try c.decodeIfPresent(String.self, forKey: .body)
        kind = try c.decodeIfPresent(Kind.self, forKey: .kind) ?? .action
        offURL = try c.decodeIfPresent(String.self, forKey: .offURL)
        offBody = try c.decodeIfPresent(String.self, forKey: .offBody)
        auth = try c.decodeIfPresent(Auth.self, forKey: .auth) ?? .none
        headers = try c.decodeIfPresent([String: String].self, forKey: .headers) ?? [:]
    }

    /// Monta a requisição. Para `toggle`, `on == false` usa `offURL`/`offBody` quando existirem.
    public func makeRequest(on: Bool = true, token: String?) throws -> URLRequest {
        let address = (kind == .toggle && !on) ? (offURL ?? url) : url
        guard let target = URL(string: address.trimmingCharacters(in: .whitespaces)), HTTP.isAllowed(target) else {
            throw URLError(.unsupportedURL)
        }
        var request = URLRequest(url: target, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.httpMethod = method.rawValue
        for (key, value) in headers { request.setValue(value, forHTTPHeaderField: key) }
        let payload = (kind == .toggle && !on) ? (offBody ?? body) : body
        if method != .GET, let payload, !payload.isEmpty {
            request.httpBody = Data(payload.utf8)
            if request.value(forHTTPHeaderField: "Content-Type") == nil {
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }
        if auth != .none {
            guard let token, !token.isEmpty else { throw CommandError.missingToken }
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.setValue("DriveLab/1.0", forHTTPHeaderField: "User-Agent")
        return request
    }

    /// Comando de demonstração: consulta pública e inofensiva, útil para testar a rede no carro.
    public static let demo = RemoteCommand(
        id: "demo.http", title: "Teste de rede", symbol: "antenna.radiowaves.left.and.right", method: .GET,
        url: "https://api.open-meteo.com/v1/forecast?latitude=-23.6&longitude=-46.6&current=is_day")
}

public enum CommandError: Error, Equatable {
    case missingToken
}

public struct CommandResult: Codable, Hashable, Sendable {
    public var commandID: String
    public var date: Date
    public var status: Int?
    public var ok: Bool
    public var durationMs: Int?
    public var summary: String
}

public struct CommandCenter: Sendable {
    public let store: SharedStore
    public let log: EventLog?
    public let secrets: SecretStore
    public let transport: HTTPTransport

    public init(store: SharedStore = .shared, log: EventLog? = .shared, secrets: SecretStore = .shared,
                transport: @escaping HTTPTransport = HTTP.live) {
        self.store = store
        self.log = log
        self.secrets = secrets
        self.transport = transport
    }

    /// Comandos cadastrados no próprio iPhone.
    public var local: [RemoteCommand] { store.value([RemoteCommand].self, forKey: StoreKey.commands) ?? [] }
    /// Comandos vindos da configuração remota (painel Vercel).
    public var remote: [RemoteCommand] { store.value(DriveConfig.self, forKey: StoreKey.config)?.commands ?? [] }

    /// Locais primeiro; um comando remoto com o mesmo id de um local é ignorado.
    public var all: [RemoteCommand] {
        var seen = Set<String>()
        let merged = (local + remote).filter { seen.insert($0.id).inserted }
        return merged.isEmpty ? [.demo] : merged
    }

    public func command(id: String) -> RemoteCommand? { all.first { $0.id == id } }

    public func save(_ commands: [RemoteCommand]) { store.set(commands, forKey: StoreKey.commands) }

    public func upsert(_ command: RemoteCommand) {
        var list = local
        if let i = list.firstIndex(where: { $0.id == command.id }) { list[i] = command } else { list.append(command) }
        save(list)
    }

    public func delete(id: String) {
        save(local.filter { $0.id != id })
        secrets.write(nil, for: SecretStore.commandAccount(id))
    }

    public func isOn(_ id: String) -> Bool {
        (store.value([String: Bool].self, forKey: StoreKey.commandStates) ?? [:])[id] ?? false
    }

    func setOn(_ id: String, _ value: Bool) {
        var states = store.value([String: Bool].self, forKey: StoreKey.commandStates) ?? [:]
        states[id] = value
        store.set(states, forKey: StoreKey.commandStates)
    }

    public func lastResult(_ id: String) -> CommandResult? {
        (store.value([String: CommandResult].self, forKey: StoreKey.commandResults) ?? [:])[id]
    }

    func saveResult(_ result: CommandResult) {
        var all = store.value([String: CommandResult].self, forKey: StoreKey.commandResults) ?? [:]
        all[result.commandID] = result
        store.set(all, forKey: StoreKey.commandResults)
    }

    func token(for command: RemoteCommand) -> String? {
        switch command.auth {
        case .none: nil
        case .bearer: secrets.read(SecretStore.commandAccount(command.id))
        case .panel: secrets.read(SecretStore.panelTokenAccount)
        }
    }

    /// Executa o comando. Em `toggle`, alterna o estado somente se o servidor responder 2xx.
    public func run(_ command: RemoteCommand, source: LogEvent.Source) async -> CommandResult {
        let target = command.kind == .toggle ? !isOn(command.id) : true
        let result: CommandResult
        do {
            let request = try command.makeRequest(on: target, token: token(for: command))
            let response = try await HTTP.send(request, label: "Comando · \(command.title)", source: source,
                                               log: log, transport: transport)
            if response.ok, command.kind == .toggle { setOn(command.id, target) }
            let text = String(decoding: response.data.prefix(120), as: UTF8.self)
                .replacingOccurrences(of: "\n", with: " ")
            result = CommandResult(commandID: command.id, date: Date(), status: response.status, ok: response.ok,
                                   durationMs: response.durationMs,
                                   summary: response.ok ? "HTTP \(response.status)" : "HTTP \(response.status) \(text)")
        } catch CommandError.missingToken {
            log?.record(source, "Comando · \(command.title)", detail: "Token não configurado", ok: false)
            result = CommandResult(commandID: command.id, date: Date(), status: nil, ok: false, durationMs: nil,
                                   summary: "Token não configurado")
        } catch {
            result = CommandResult(commandID: command.id, date: Date(), status: nil, ok: false, durationMs: nil,
                                   summary: HTTP.describe(error))
        }
        saveResult(result)
        return result
    }
}
