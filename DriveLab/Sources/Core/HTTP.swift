import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Função que executa uma requisição. Nos testes é substituída por uma falsa.
public typealias HTTPTransport = @Sendable (URLRequest) async throws -> (Data, Int)

public struct HTTPResult: Sendable {
    public let status: Int
    public let data: Data
    public let durationMs: Int
    public var ok: Bool { (200..<300).contains(status) }
}

public enum HTTP {
    public static let live: HTTPTransport = { request in
        let (data, response) = try await URLSession.shared.data(for: request)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }

    /// Executa a requisição e registra método, endereço, status e duração.
    /// Cabeçalhos e corpo nunca são registrados, pois podem conter tokens.
    public static func send(_ request: URLRequest, label: String, source: LogEvent.Source,
                            log: EventLog?, transport: HTTPTransport = live) async throws -> HTTPResult {
        let started = Date()
        let target = "\(request.httpMethod ?? "GET") \(request.url?.host ?? "?")\(request.url?.path ?? "")"
        do {
            let (data, status) = try await transport(request)
            let ms = Int(Date().timeIntervalSince(started) * 1000)
            let ok = (200..<300).contains(status)
            log?.record(.network, label, detail: "\(source.title) · \(target) · HTTP \(status)", ok: ok, durationMs: ms)
            return HTTPResult(status: status, data: data, durationMs: ms)
        } catch {
            let ms = Int(Date().timeIntervalSince(started) * 1000)
            log?.record(.network, label, detail: "\(source.title) · \(target) · \(describe(error))", ok: false, durationMs: ms)
            throw error
        }
    }

    public static func describe(_ error: Error) -> String {
        if let e = error as? URLError {
            switch e.code {
            case .notConnectedToInternet: return "Sem conexão com a internet"
            case .timedOut: return "Tempo esgotado"
            case .cannotFindHost, .dnsLookupFailed: return "Servidor não encontrado"
            case .secureConnectionFailed, .serverCertificateUntrusted: return "Falha na conexão segura"
            case .badServerResponse: return "Resposta inválida do servidor"
            case .cannotParseResponse: return "Resposta em formato inesperado"
            case .unsupportedURL, .badURL: return "Endereço inválido"
            case .cancelled: return "Cancelado"
            default: return "Erro de rede (\(e.code.rawValue))"
            }
        }
        if error is DecodingError { return "Resposta em formato inesperado" }
        return String(describing: error)
    }

    /// Aceita apenas HTTPS com host e sem usuário/senha embutidos na URL.
    public static func isAllowed(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && !(url.host ?? "").isEmpty && url.user == nil && url.password == nil
    }
}
