import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

enum Place: String, CaseIterable, Identifiable, Codable {
    case home = "São Bernardo"
    case office = "Alphaville"
    var id: String { rawValue }
    var other: Self { self == .home ? .office : .home }
    var endpoint: URL {
        let coords = self == .home ? "latitude=-23.69&longitude=-46.55" : "latitude=-23.50&longitude=-46.85"
        return URL(string: "https://api.open-meteo.com/v1/forecast?\(coords)&current=temperature_2m,weather_code&timeformat=unixtime")!
    }
}

struct Reading: Codable, Equatable {
    let time: Int
    let temperature_2m: Double
    let weather_code: Int
    var date: Date { Date(timeIntervalSince1970: Double(time)) }
    var degrees: String { "\(Int(temperature_2m.rounded()))°" }
    var condition: (title: String, icon: String) {
        switch weather_code {
        case 0: return ("Céu limpo", "sun.max.fill")
        case 1, 2: return ("Poucas nuvens", "cloud.sun.fill")
        case 3: return ("Nublado", "cloud.fill")
        case 45, 48: return ("Neblina", "cloud.fog.fill")
        case 51...57: return ("Garoa", "cloud.drizzle.fill")
        case 61...67, 80...82: return ("Chuva", "cloud.rain.fill")
        case 71...77, 85, 86: return ("Neve", "cloud.snow.fill")
        case 95...99: return ("Trovoadas", "cloud.bolt.rain.fill")
        default: return ("Sem descrição", "thermometer.medium")
        }
    }
}

struct Report {
    let value: Reading?
    let offline: Bool
}

enum Weather {
    private struct Envelope: Decodable { let current: Reading }
    static func decode(_ data: Data, status: Int) throws -> Reading {
        guard status == 200 else { throw URLError(.badServerResponse) }
        let r = try JSONDecoder().decode(Envelope.self, from: data).current
        guard (-100...70).contains(r.temperature_2m), r.time > 0 else { throw URLError(.cannotParseResponse) }
        return r
    }
    static func cached(_ place: Place, store: UserDefaults = .standard) -> Reading? {
        guard let data = store.data(forKey: place.id) else { return nil }
        return try? JSONDecoder().decode(Reading.self, from: data)
    }
    static func load(_ place: Place, store: UserDefaults = .standard,
                     fetch: (URL) async throws -> (Data, Int) = request) async -> Report {
        do {
            let (data, status) = try await fetch(place.endpoint)
            let r = try decode(data, status: status)
            store.set(try JSONEncoder().encode(r), forKey: place.id)
            return Report(value: r, offline: false)
        } catch {
            return Report(value: cached(place, store: store), offline: true)
        }
    }
    static func request(_ url: URL) async throws -> (Data, Int) {
        let req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 6)
        let (data, response) = try await URLSession.shared.data(for: req)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }
}

struct Parking {
    let store: UserDefaults
    init(_ store: UserDefaults = .standard) { self.store = store }
    var start: Date? { store.object(forKey: "parked") as? Date }
    var lastMinutes: Int? { store.object(forKey: "last") as? Int }
    func toggle(now: Date = Date()) {
        if let start {
            store.set(max(0, Int(now.timeIntervalSince(start) / 60)), forKey: "last")
            store.removeObject(forKey: "parked")
        } else {
            store.set(now, forKey: "parked")
        }
    }
}
