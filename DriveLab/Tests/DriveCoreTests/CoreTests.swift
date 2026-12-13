import XCTest
@testable import DriveCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

final class CoreTests: XCTestCase {
    var suite = ""
    var store: SharedStore!

    override func setUp() {
        suite = "drivelab.tests.\(UUID().uuidString)"
        store = SharedStore(defaults: UserDefaults(suiteName: suite)!)
    }

    override func tearDown() { UserDefaults().removePersistentDomain(forName: suite) }

    static let sample = Data(#"""
    {"current":{"time":1720000000,"temperature_2m":24.6,"apparent_temperature":26.1,
    "relative_humidity_2m":71,"wind_speed_10m":9.4,"weather_code":61,"is_day":1},
    "daily":{"time":[1719975600],"temperature_2m_max":[27.9],"temperature_2m_min":[17.2]}}
    """#.utf8)

    func stub(_ data: Data, _ status: Int) -> HTTPTransport { { _ in (data, status) } }

    // MARK: Clima

    func testDecodeAndRounding() throws {
        let r = try WeatherService.decode(Self.sample, status: 200)
        XCTAssertEqual(r.degrees, "25°")
        XCTAssertEqual(r.condition.title, "Chuva")
        XCTAssertEqual(r.high, 27.9)
        XCTAssertEqual(r.low, 17.2)
        XCTAssertEqual(WeatherReading.degrees(-0.4), "0°")
        XCTAssertEqual(WeatherReading.degrees(-2.6), "-3°")
    }

    func testDecodeRejectsBadStatusAndJSON() {
        XCTAssertThrowsError(try WeatherService.decode(Self.sample, status: 503))
        XCTAssertThrowsError(try WeatherService.decode(Data("{}".utf8), status: 200))
        let absurd = Data(#"{"current":{"time":1,"temperature_2m":300,"weather_code":0}}"#.utf8)
        XCTAssertThrowsError(try WeatherService.decode(absurd, status: 200))
    }

    func testWeatherCacheFallback() async {
        let log = EventLog(store: store)
        let ok = await WeatherService(store: store, log: log, transport: stub(Self.sample, 200)).load(.saoBernardo, source: .app)
        XCTAssertFalse(ok.isFromCache)
        XCTAssertNotNil(ok.fetchedAt)
        let down = await WeatherService(store: store, log: log, transport: stub(Data(), 500)).load(.saoBernardo, source: .widget)
        XCTAssertTrue(down.isFromCache)
        XCTAssertEqual(down.reading, ok.reading)
        XCTAssertNotNil(down.error)
        let never = await WeatherService(store: store, log: log, transport: stub(Data(), 200)).load(.alphaville, source: .widget)
        XCTAssertNil(never.reading)
        XCTAssertEqual(log.events.count, 3)
        XCTAssertEqual(log.events.filter(\.ok).count, 2) // 200 vazio conta como HTTP ok; o JSON é que falha
    }

    func testPlaceURLAndRotation() {
        let url = Place.saoBernardo.weatherURL.absoluteString
        XCTAssertTrue(url.hasPrefix("https://api.open-meteo.com/v1/forecast?latitude=-23.69&longitude=-46.55"))
        XCTAssertTrue(url.contains("timeformat=unixtime"))
        let book = PlaceBook(store: store)
        XCTAssertEqual(book.selected, .saoBernardo)
        XCTAssertEqual(book.advance(), .alphaville)
        XCTAssertEqual(book.advance(), .saoBernardo)
    }

    func testRemotePlacesReplaceDefaults() {
        let custom = Place(id: "x", name: "Centro", latitude: -23.5, longitude: -46.6)
        store.set(DriveConfig(places: [custom]), forKey: StoreKey.config)
        XCTAssertEqual(PlaceBook(store: store).places, [custom])
        XCTAssertEqual(PlaceBook(store: store).selected, custom)
    }

    // MARK: Estacionamento

    func testParking() {
        let p = Parking(store: store)
        let now = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertNil(p.toggle(now: now))
        XCTAssertEqual(p.start, now)
        let s = p.toggle(now: now.addingTimeInterval(125))
        XCTAssertEqual(s?.minutes, 2)
        XCTAssertNil(p.start)
        XCTAssertEqual(p.last?.minutes, 2)
        p.begin(now: now)
        p.begin(now: now.addingTimeInterval(60)) // segundo início é ignorado
        XCTAssertEqual(p.start, now)
        XCTAssertEqual(p.finish(now: now.addingTimeInterval(-30))?.minutes, 0) // relógio voltou
        XCTAssertEqual(p.history.count, 2)
    }

    // MARK: Comandos

    func testCommandRequestAndToggle() async throws {
        let secrets = SecretStore(accessGroup: "t", inMemory: true)
        let cmd = RemoteCommand(id: "lamp", title: "Luz", method: .POST, url: "https://example.com/on",
                                body: #"{"s":1}"#, kind: .toggle, offURL: "https://example.com/off", auth: .bearer)
        XCTAssertThrowsError(try cmd.makeRequest(token: nil))
        let on = try cmd.makeRequest(on: true, token: "t")
        XCTAssertEqual(on.url?.path, "/on")
        XCTAssertEqual(on.value(forHTTPHeaderField: "Authorization"), "Bearer t")
        XCTAssertEqual(on.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try cmd.makeRequest(on: false, token: "t").url?.path, "/off")

        secrets.write("t", for: SecretStore.commandAccount("lamp"))
        defer { secrets.write(nil, for: SecretStore.commandAccount("lamp")) }
        let center = CommandCenter(store: store, log: EventLog(store: store), secrets: secrets, transport: stub(Data("ok".utf8), 200))
        center.upsert(cmd)
        XCTAssertFalse(center.isOn("lamp"))
        let r1 = await center.run(cmd, source: .intent)
        XCTAssertTrue(r1.ok)
        XCTAssertTrue(center.isOn("lamp"))
        _ = await center.run(cmd, source: .intent)
        XCTAssertFalse(center.isOn("lamp"))

        let failing = CommandCenter(store: store, log: nil, secrets: secrets, transport: stub(Data(), 500))
        let r3 = await failing.run(cmd, source: .intent)
        XCTAssertFalse(r3.ok)
        XCTAssertFalse(failing.isOn("lamp")) // estado não muda sem 2xx
        XCTAssertEqual(failing.lastResult("lamp")?.status, 500)
    }

    func testCommandRejectsHTTPAndMissingToken() async {
        let plain = RemoteCommand(title: "x", url: "http://example.com")
        XCTAssertThrowsError(try plain.makeRequest(token: nil))
        let panel = RemoteCommand(id: "p", title: "Painel", url: "https://example.com", auth: .panel)
        let center = CommandCenter(store: store, log: nil, secrets: SecretStore(accessGroup: "none", inMemory: true), transport: stub(Data(), 200))
        let r = await center.run(panel, source: .app)
        XCTAssertEqual(r.summary, "Token não configurado")
    }

    func testCommandListMergeAndDemo() {
        let center = CommandCenter(store: store, log: nil, secrets: SecretStore(accessGroup: "t", inMemory: true))
        XCTAssertEqual(center.all, [.demo])
        let a = RemoteCommand(id: "a", title: "A", url: "https://a.com")
        store.set(DriveConfig(commands: [a, RemoteCommand(id: "b", title: "B", url: "https://b.com")]), forKey: StoreKey.config)
        center.upsert(RemoteCommand(id: "a", title: "A local", url: "https://a.com"))
        XCTAssertEqual(center.all.map(\.title), ["A local", "B"])
        center.delete(id: "a")
        XCTAssertEqual(center.all.map(\.id), ["a", "b"])
    }

    // MARK: Configuração remota

    func testConfigTolerantDecoding() throws {
        let json = Data(#"""
        {"schema":1,"greeting":"Olá","commands":[{"id":"c","title":"Portão","url":"https://x.com/h"}],
         "places":[{"id":"p","name":"Casa","latitude":-23.6,"longitude":-46.5}],"extra":true}
        """#.utf8)
        let c = try ConfigService.decode(json)
        XCTAssertEqual(c.greeting, "Olá")
        XCTAssertEqual(c.commands?.first?.method, .POST)
        XCTAssertEqual(c.commands?.first?.kind, .action)
        XCTAssertThrowsError(try ConfigService.decode(Data(#"{"schema":2}"#.utf8)))
    }

    func testConfigRefresh() async throws {
        let svc = ConfigService(store: store, log: nil, transport: stub(Data(#"{"schema":1,"note":"N"}"#.utf8), 200))
        svc.setURL("  https://painel.example/api/config ")
        XCTAssertEqual(svc.url, "https://painel.example/api/config")
        let c = try await svc.refresh(source: .app)
        XCTAssertEqual(c.note, "N")
        XCTAssertEqual(svc.current?.note, "N")
        svc.setURL("http://inseguro.example")
        do { _ = try await svc.refresh(source: .app); XCTFail("deveria recusar http") } catch {}
    }

    // MARK: Navegador

    func testResolveAddress() {
        XCTAssertEqual(BrowserStore.resolve("apple.com/br")?.absoluteString, "https://apple.com/br")
        XCTAssertEqual(BrowserStore.resolve("http://example.com")?.absoluteString, "https://example.com")
        XCTAssertEqual(BrowserStore.resolve("https://example.com/a?b=1")?.absoluteString, "https://example.com/a?b=1")
        XCTAssertEqual(BrowserStore.resolve("previsão do tempo")?.host, "www.google.com")
        XCTAssertEqual(BrowserStore.resolve("localhost")?.host, "www.google.com")
        XCTAssertNil(BrowserStore.resolve("   "))
        XCTAssertNil(BrowserStore.resolve("https://user:pw@example.com"))
    }

    func testFavoritesAndHistory() {
        let b = BrowserStore(store: store)
        b.toggleFavorite(title: "", url: "https://example.com/")
        XCTAssertTrue(b.isFavorite("https://example.com"))
        XCTAssertEqual(b.favorites.first?.title, "example.com")
        b.toggleFavorite(title: "", url: "https://example.com")
        XCTAssertTrue(b.favorites.isEmpty)
        b.record(title: "A", url: "https://a.com")
        b.record(title: "A2", url: "https://a.com/")
        b.record(title: "B", url: "https://b.com")
        XCTAssertEqual(b.history.map(\.title), ["B", "A2"])
        for i in 0..<250 { b.record(title: "\(i)", url: "https://x.com/\(i)") }
        XCTAssertEqual(b.history.count, BrowserStore.historyLimit)
    }

    // MARK: Registro, diagnóstico e compatibilidade

    func testLogLimitAndExport() {
        let log = EventLog(store: store)
        for i in 0..<(EventLog.limit + 20) { log.record(.app, "e\(i)") }
        XCTAssertEqual(log.events.count, EventLog.limit)
        XCTAssertEqual(log.events.first?.title, "e\(EventLog.limit + 19)")
        XCTAssertTrue(log.export().contains("[app] OK"))
        log.clear()
        XCTAssertTrue(log.events.isEmpty)
    }

    func testDiagnosticsAndRotation() {
        let d = Diagnostics(store: store)
        d.noteTimeline(WidgetKind.probe)
        d.noteTap(WidgetKind.probe, action: "Testar")
        d.noteTap(WidgetKind.probe, action: "Testar")
        XCTAssertEqual(d.activity(WidgetKind.probe).tapCount, 2)
        XCTAssertEqual(d.activity(WidgetKind.probe).timelineCount, 1)
        XCTAssertEqual(d.rotate(count: 3), 1)
        XCTAssertEqual(d.rotate(count: 3), 2)
        XCTAssertEqual(d.rotate(count: 3), 0)
    }

    func testCompatibilityReport() {
        let c = Compatibility(store: store)
        c.set("w.probe.tap", result: .pass, note: "ok | rápido")
        XCTAssertEqual(c.summary[.pass], 1)
        XCTAssertEqual(c.summary[.pending], Compatibility.catalog.count - 1)
        let report = c.report(header: ["iOS 27.2"])
        XCTAssertTrue(report.contains("| Funciona | ok / rápido |"))
        XCTAssertEqual(Set(Compatibility.catalog.map(\.id)).count, Compatibility.catalog.count)
    }

    func testGreeting() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let base = Date(timeIntervalSince1970: 0) // 00:00 UTC
        XCTAssertEqual(Profile.greeting(at: base, calendar: cal), "Boa noite")
        XCTAssertEqual(Profile.greeting(at: base.addingTimeInterval(9 * 3600), calendar: cal), "Bom dia")
        XCTAssertEqual(Profile.greeting(at: base.addingTimeInterval(15 * 3600), calendar: cal), "Boa tarde")
    }

    // MARK: Rede real (opcional): DRIVELAB_LIVE=1 swift test

    func testLiveOpenMeteo() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DRIVELAB_LIVE"] == "1", "Defina DRIVELAB_LIVE=1")
        for place in Place.defaults {
            let r = await WeatherService(store: store, log: nil).load(place, source: .app)
            XCTAssertNotNil(r.reading, "\(place.name): \(r.error ?? "")")
            XCTAssertFalse(r.isFromCache)
        }
    }
}
