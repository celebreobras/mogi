import Foundation

@main struct Check {
    static func main() async throws {
        let suite = UUID().uuidString
        let store = UserDefaults(suiteName: suite)!
        defer { store.removePersistentDomain(forName: suite) }
        let parking = Parking(store)
        let now = Date()
        precondition(parking.start == nil)
        parking.toggle(now: now)
        precondition(parking.start == now)
        parking.toggle(now: now.addingTimeInterval(125))
        precondition(parking.start == nil && parking.lastMinutes == 2)
        let data = Data(#"{"current":{"temperature_2m":24.6,"time":1720000000,"weather_code":61}}"#.utf8)
        let report = await Weather.load(.home, store: store) { _ in (data, 200) }
        precondition(report.value?.degrees == "25°" && report.value?.condition.title == "Chuva")
        let fallback = await Weather.load(.home, store: store) { _ in (data, 503) }
        precondition(fallback.offline && fallback.value == report.value)
        let empty = await Weather.load(.office, store: store) { _ in (Data(), 200) }
        precondition(empty.offline && empty.value == nil && Place.home.other == .office)
        print("OK • estacionamento, arredondamento, clima, HTTP, cache, JSON inválido, locais")
        if CommandLine.arguments.contains("--live") {
            for place in Place.allCases {
                let (bytes, status) = try await Weather.request(place.endpoint)
                let reading = try Weather.decode(bytes, status: status)
                print(place.id, status, reading.degrees, reading.condition.title, reading.date)
            }
        }
    }
}
