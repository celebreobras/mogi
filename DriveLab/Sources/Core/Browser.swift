import Foundation

public struct Site: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var url: String

    public init(id: String = UUID().uuidString, title: String, url: String) {
        self.id = id
        self.title = title
        self.url = url
    }

    public var host: String { URL(string: url)?.host ?? url }
}

public struct HistoryItem: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var url: String
    public var date: Date

    public init(id: UUID = UUID(), title: String, url: String, date: Date = Date()) {
        self.id = id
        self.title = title
        self.url = url
        self.date = date
    }
}

/// Favoritos, histórico e interpretação da barra de endereço.
public struct BrowserStore: Sendable {
    public static let historyLimit = 200
    public let store: SharedStore
    public init(store: SharedStore = .shared) { self.store = store }

    public static let shortcuts: [Site] = [
        Site(id: "google", title: "Google", url: "https://www.google.com/"),
        Site(id: "youtube", title: "YouTube", url: "https://m.youtube.com/"),
        Site(id: "maps", title: "Google Maps", url: "https://www.google.com/maps"),
        Site(id: "waze", title: "Waze", url: "https://www.waze.com/live-map"),
        Site(id: "g1", title: "g1", url: "https://g1.globo.com/"),
        Site(id: "openmeteo", title: "Open-Meteo", url: "https://open-meteo.com/"),
    ]

    public var favorites: [Site] { store.value([Site].self, forKey: StoreKey.favorites) ?? [] }
    public var history: [HistoryItem] { store.value([HistoryItem].self, forKey: StoreKey.history) ?? [] }

    public func isFavorite(_ url: String) -> Bool { favorites.contains { Self.same($0.url, url) } }

    public func toggleFavorite(title: String, url: String) {
        var list = favorites
        if let i = list.firstIndex(where: { Self.same($0.url, url) }) {
            list.remove(at: i)
        } else {
            list.append(Site(title: title.isEmpty ? (URL(string: url)?.host ?? url) : title, url: url))
        }
        store.set(list, forKey: StoreKey.favorites)
    }

    public func removeFavorite(id: String) { store.set(favorites.filter { $0.id != id }, forKey: StoreKey.favorites) }

    /// Registra uma visita. Visitas repetidas em sequência à mesma página atualizam a anterior.
    public func record(title: String, url: String, date: Date = Date()) {
        var list = history
        if let first = list.first, Self.same(first.url, url) { list.removeFirst() }
        list.insert(HistoryItem(title: title, url: url, date: date), at: 0)
        if list.count > Self.historyLimit { list.removeLast(list.count - Self.historyLimit) }
        store.set(list, forKey: StoreKey.history)
    }

    public func clearHistory() { store.remove(StoreKey.history) }

    static func same(_ a: String, _ b: String) -> Bool {
        func norm(_ s: String) -> String { s.hasSuffix("/") ? String(s.dropLast()) : s }
        return norm(a).lowercased() == norm(b).lowercased()
    }

    /// Interpreta o texto digitado:
    /// - endereço com esquema → usa (http vira https);
    /// - algo como "site.com.br/x" → acrescenta https://;
    /// - qualquer outra coisa → pesquisa no Google.
    public static func resolve(_ input: String) -> URL? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let lower = text.lowercased()
        if lower.hasPrefix("https://") {
            return URL(string: text).flatMap { HTTP.isAllowed($0) ? $0 : nil }
        }
        if lower.hasPrefix("http://") {
            return URL(string: "https://" + text.dropFirst(7)).flatMap { HTTP.isAllowed($0) ? $0 : nil }
        }
        if !text.contains(" "), !text.contains("://"), text.contains("."),
           let url = URL(string: "https://" + text), let host = url.host, host.contains("."),
           !host.hasPrefix("."), !host.hasSuffix("."), HTTP.isAllowed(url) {
            return url
        }
        var search = URLComponents(string: "https://www.google.com/search")!
        search.queryItems = [URLQueryItem(name: "q", value: text)]
        return search.url
    }
}
