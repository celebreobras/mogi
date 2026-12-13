import SwiftUI
import Network
import AVFoundation
import UIKit

/// Estado da rede via NWPathMonitor.
@MainActor
@Observable
final class Connectivity {
    var online = false
    var interface = "Verificando"
    var expensive = false
    var constrained = false
    var changedAt: Date?

    private let monitor = NWPathMonitor()

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            let interface: String
            if path.usesInterfaceType(.wifi) { interface = "Wi-Fi" }
            else if path.usesInterfaceType(.cellular) { interface = "Celular" }
            else if path.usesInterfaceType(.wiredEthernet) { interface = "Cabo" }
            else { interface = online ? "Outra" : "Sem conexão" }
            let expensive = path.isExpensive
            let constrained = path.isConstrained
            Task { @MainActor in
                self?.apply(online: online, interface: interface, expensive: expensive, constrained: constrained)
            }
        }
        monitor.start(queue: DispatchQueue(label: "drivelab.connectivity"))
    }

    private func apply(online: Bool, interface: String, expensive: Bool, constrained: Bool) {
        let changed = self.online != online || self.interface != interface
        self.online = online
        self.interface = interface
        self.expensive = expensive
        self.constrained = constrained
        if changed {
            changedAt = Date()
            EventLog.shared.record(.system, "Rede: \(interface)", detail: online ? "conectado" : "sem conexão", ok: online)
        }
    }

    var summary: String {
        guard online else { return "Sem conexão" }
        var parts = [interface]
        if expensive { parts.append("tarifada") }
        if constrained { parts.append("modo dados reduzidos") }
        return parts.joined(separator: " · ")
    }
}

/// Saídas e entradas de áudio atuais. "Carro" indica CarPlay.
@MainActor
@Observable
final class AudioRoutes {
    struct Port: Identifiable, Hashable {
        let id: String
        let name: String
        let kind: String
    }

    var outputs: [Port] = []
    var inputs: [Port] = []
    var changes = 0
    var lastReason = "—"

    var isCarAudio: Bool { outputs.contains { $0.kind == "Carro (CarPlay)" } }

    init() {
        refresh()
        NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            let raw = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt) ?? 0
            Task { @MainActor in self?.routeChanged(reason: raw) }
        }
    }

    func refresh() {
        let route = AVAudioSession.sharedInstance().currentRoute
        outputs = route.outputs.map { Port(id: $0.uid, name: $0.portName, kind: Self.describe($0.portType)) }
        inputs = route.inputs.map { Port(id: $0.uid, name: $0.portName, kind: Self.describe($0.portType)) }
    }

    private func routeChanged(reason raw: UInt) {
        refresh()
        changes += 1
        lastReason = Self.reason(raw)
        EventLog.shared.record(.media, "Rota de áudio alterada",
                               detail: "\(lastReason) · " + outputs.map { "\($0.name) (\($0.kind))" }.joined(separator: ", "))
    }

    static func describe(_ type: AVAudioSession.Port) -> String {
        switch type {
        case .carAudio: "Carro (CarPlay)"
        case .airPlay: "AirPlay"
        case .bluetoothA2DP: "Bluetooth A2DP"
        case .bluetoothHFP: "Bluetooth HFP"
        case .bluetoothLE: "Bluetooth LE"
        case .builtInSpeaker: "Alto-falante"
        case .builtInReceiver: "Receptor"
        case .builtInMic: "Microfone"
        case .headphones: "Fones"
        case .HDMI: "HDMI"
        case .usbAudio: "USB"
        case .lineOut: "Saída de linha"
        default: type.rawValue
        }
    }

    static func reason(_ raw: UInt) -> String {
        switch AVAudioSession.RouteChangeReason(rawValue: raw) ?? .unknown {
        case .newDeviceAvailable: "novo dispositivo"
        case .oldDeviceUnavailable: "dispositivo removido"
        case .categoryChange: "categoria alterada"
        case .override: "substituição"
        case .wakeFromSleep: "despertar"
        case .noSuitableRouteForCategory: "sem rota adequada"
        case .routeConfigurationChange: "configuração alterada"
        default: "desconhecido"
        }
    }
}

/// Cenas conectadas ao app. Telas externas e CarPlay aparecem como funções de cena diferentes.
@MainActor
@Observable
final class SceneMonitor {
    struct Info: Identifiable, Hashable {
        let id: String
        let role: String
        let state: String
        let screen: String
    }

    var scenes: [Info] = []

    init() {
        for name in [UIScene.willConnectNotification, UIScene.didDisconnectNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let connected = note.name == UIScene.willConnectNotification
                let role = (note.object as? UIScene)?.session.role.rawValue ?? "?"
                Task { @MainActor in
                    EventLog.shared.record(.system, connected ? "Cena conectada" : "Cena desconectada", detail: role)
                    self?.refresh()
                }
            }
        }
        refresh()
    }

    func refresh() {
        scenes = UIApplication.shared.connectedScenes.map { scene in
            let screen: String
            if let window = scene as? UIWindowScene {
                let b = window.screen.bounds
                screen = "\(Int(b.width))×\(Int(b.height)) pt · \(Int(window.screen.scale))x · \(window.screen.maximumFramesPerSecond) fps"
            } else {
                screen = "—"
            }
            return Info(id: scene.session.persistentIdentifier, role: Self.describe(scene.session.role),
                        state: Self.describe(scene.activationState), screen: screen)
        }
    }

    static func describe(_ role: UISceneSession.Role) -> String {
        switch role {
        case .windowApplication: "Janela do app"
        case .windowExternalDisplayNonInteractive: "Tela externa"
        default: role.rawValue
        }
    }

    static func describe(_ state: UIScene.ActivationState) -> String {
        switch state {
        case .foregroundActive: "ativa"
        case .foregroundInactive: "inativa"
        case .background: "segundo plano"
        case .unattached: "desanexada"
        @unknown default: "desconhecido"
        }
    }
}

enum DeviceInfo {
    /// Identificador do modelo, por exemplo "iPhone17,1".
    static var model: String {
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { buffer in
            String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self)
        }
    }

    @MainActor static var system: String { "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)" }

    static var appVersion: String {
        let info = Bundle.main.infoDictionary ?? [:]
        return "\(info["CFBundleShortVersionString"] as? String ?? "?") (\(info["CFBundleVersion"] as? String ?? "?"))"
    }

    static var bundleID: String { Bundle.main.bundleIdentifier ?? "?" }
}
