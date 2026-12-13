import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Local com coordenadas regionais fixas. O app não usa GPS.
public struct Place: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var latitude: Double
    public var longitude: Double

    public init(id: String, name: String, latitude: Double, longitude: Double) {
        self.id = id
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
    }

    public static let saoBernardo = Place(id: "sbc", name: "São Bernardo", latitude: -23.69, longitude: -46.55)
    public static let alphaville = Place(id: "alphaville", name: "Alphaville", latitude: -23.50, longitude: -46.85)
    public static let defaults = [saoBernardo, alphaville]

    /// Consulta da Open-Meteo: condição atual e mínima/máxima do dia.
    public var weatherURL: URL {
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        c.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.2f", latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.2f", longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code,is_day"),
            URLQueryItem(name: "daily", value: "temperature_2m_max,temperature_2m_min"),
            URLQueryItem(name: "forecast_days", value: "1"),
            URLQueryItem(name: "timeformat", value: "unixtime"),
            URLQueryItem(name: "timezone", value: "auto"),
        ]
        return c.url!
    }
}

/// Lista de locais (padrão ou vinda da configuração remota) e o local selecionado.
/// A seleção é compartilhada: alternar no widget muda o app e vice-versa.
public struct PlaceBook: Sendable {
    public let store: SharedStore
    public init(store: SharedStore = .shared) { self.store = store }

    public var places: [Place] {
        let remote = store.value(DriveConfig.self, forKey: StoreKey.config)?.places ?? []
        return remote.isEmpty ? Place.defaults : remote
    }

    public var selected: Place {
        let id = store.defaults.string(forKey: StoreKey.place)
        return places.first { $0.id == id } ?? places[0]
    }

    public func select(_ place: Place) { store.defaults.set(place.id, forKey: StoreKey.place) }

    /// Avança para o próximo local da lista, voltando ao primeiro no fim.
    @discardableResult
    public func advance() -> Place {
        let list = places
        let index = list.firstIndex(of: selected) ?? 0
        let next = list[(index + 1) % list.count]
        select(next)
        return next
    }
}

public struct WeatherCondition: Equatable, Sendable {
    public let title: String
    public let symbol: String

    /// Códigos WMO usados pela Open-Meteo, traduzidos para português.
    public static func from(code: Int, isDay: Bool = true) -> WeatherCondition {
        switch code {
        case 0: WeatherCondition(title: "Céu limpo", symbol: isDay ? "sun.max.fill" : "moon.stars.fill")
        case 1: WeatherCondition(title: "Predomínio de sol", symbol: isDay ? "sun.min.fill" : "moon.fill")
        case 2: WeatherCondition(title: "Parcialmente nublado", symbol: isDay ? "cloud.sun.fill" : "cloud.moon.fill")
        case 3: WeatherCondition(title: "Nublado", symbol: "cloud.fill")
        case 45, 48: WeatherCondition(title: "Neblina", symbol: "cloud.fog.fill")
        case 51, 53, 55, 56, 57: WeatherCondition(title: "Garoa", symbol: "cloud.drizzle.fill")
        case 61, 63, 66: WeatherCondition(title: "Chuva", symbol: "cloud.rain.fill")
        case 65, 67: WeatherCondition(title: "Chuva forte", symbol: "cloud.heavyrain.fill")
        case 80, 81, 82: WeatherCondition(title: "Pancadas de chuva", symbol: isDay ? "cloud.sun.rain.fill" : "cloud.moon.rain.fill")
        case 71, 73, 75, 77, 85, 86: WeatherCondition(title: "Neve", symbol: "cloud.snow.fill")
        case 95: WeatherCondition(title: "Trovoadas", symbol: "cloud.bolt.fill")
        case 96, 99: WeatherCondition(title: "Trovoadas com granizo", symbol: "cloud.bolt.rain.fill")
        default: WeatherCondition(title: "Sem descrição", symbol: "thermometer.medium")
        }
    }
}

public struct WeatherReading: Codable, Equatable, Sendable {
    public var time: Int
    public var temperature: Double
    public var apparent: Double?
    public var humidity: Double?
    public var wind: Double?
    public var code: Int
    public var isDay: Bool
    public var high: Double?
    public var low: Double?

    public init(time: Int, temperature: Double, apparent: Double? = nil, humidity: Double? = nil,
                wind: Double? = nil, code: Int, isDay: Bool = true, high: Double? = nil, low: Double? = nil) {
        self.time = time
        self.temperature = temperature
        self.apparent = apparent
        self.humidity = humidity
        self.wind = wind
        self.code = code
        self.isDay = isDay
        self.high = high
        self.low = low
    }

    public var date: Date { Date(timeIntervalSince1970: TimeInterval(time)) }
    public var condition: WeatherCondition { .from(code: code, isDay: isDay) }
    public var degrees: String { Self.degrees(temperature) }

    /// Arredonda para o inteiro mais próximo: 24,6 → "25°", -0,4 → "0°".
    public static func degrees(_ value: Double) -> String {
        let rounded = Int(value.rounded())
        return "\(rounded == 0 ? 0 : rounded)°"
    }
}

/// Resultado de uma consulta: leitura nova, leitura em cache ou nada.
public struct WeatherReport: Equatable, Sendable {
    public var place: Place
    public var reading: WeatherReading?
    public var fetchedAt: Date?
    public var isFromCache: Bool
    public var error: String?

    public init(place: Place, reading: WeatherReading?, fetchedAt: Date?, isFromCache: Bool, error: String? = nil) {
        self.place = place
        self.reading = reading
        self.fetchedAt = fetchedAt
        self.isFromCache = isFromCache
        self.error = error
    }
}

public struct WeatherService: Sendable {
    struct Cached: Codable { var reading: WeatherReading; var fetchedAt: Date }

    private struct Envelope: Decodable {
        struct Current: Decodable {
            let time: Int
            let temperature_2m: Double
            let apparent_temperature: Double?
            let relative_humidity_2m: Double?
            let wind_speed_10m: Double?
            let weather_code: Int
            let is_day: Int?
        }
        struct Daily: Decodable {
            let temperature_2m_max: [Double?]?
            let temperature_2m_min: [Double?]?
        }
        let current: Current
        let daily: Daily?
    }

    public let store: SharedStore
    public let log: EventLog?
    public let transport: HTTPTransport

    public init(store: SharedStore = .shared, log: EventLog? = .shared, transport: @escaping HTTPTransport = HTTP.live) {
        self.store = store
        self.log = log
        self.transport = transport
    }

    public static func decode(_ data: Data, status: Int) throws -> WeatherReading {
        guard status == 200 else { throw URLError(.badServerResponse) }
        let e = try JSONDecoder().decode(Envelope.self, from: data)
        let c = e.current
        guard (-90...65).contains(c.temperature_2m), c.time > 0 else { throw URLError(.cannotParseResponse) }
        return WeatherReading(
            time: c.time, temperature: c.temperature_2m, apparent: c.apparent_temperature,
            humidity: c.relative_humidity_2m, wind: c.wind_speed_10m, code: c.weather_code,
            isDay: (c.is_day ?? 1) == 1,
            high: e.daily?.temperature_2m_max?.first ?? nil,
            low: e.daily?.temperature_2m_min?.first ?? nil)
    }

    public func cached(_ place: Place) -> WeatherReport {
        let c = store.value(Cached.self, forKey: StoreKey.weather(place.id))
        return WeatherReport(place: place, reading: c?.reading, fetchedAt: c?.fetchedAt, isFromCache: true)
    }

    /// Consulta a API (timeout de 8 s). Em qualquer falha devolve o cache do local.
    public func load(_ place: Place, source: LogEvent.Source) async -> WeatherReport {
        let request = URLRequest(url: place.weatherURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        do {
            let result = try await HTTP.send(request, label: "Clima · \(place.name)", source: source, log: log, transport: transport)
            let reading = try Self.decode(result.data, status: result.status)
            let now = Date()
            store.set(Cached(reading: reading, fetchedAt: now), forKey: StoreKey.weather(place.id))
            return WeatherReport(place: place, reading: reading, fetchedAt: now, isFromCache: false)
        } catch {
            var report = cached(place)
            report.error = HTTP.describe(error)
            return report
        }
    }
}
