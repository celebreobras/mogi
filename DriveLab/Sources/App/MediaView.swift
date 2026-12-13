import SwiftUI
import AVKit
import AVFoundation
import MediaPlayer
import Combine

/// Fontes de teste. Os streams HLS são os exemplos públicos da própria Apple.
struct MediaSource: Identifiable, Hashable {
    let id: String
    let title: String
    let detail: String
    let url: URL?
    let audioOnly: Bool

    static let all: [MediaSource] = [
        MediaSource(id: "local", title: "Clipe local", detail: "20 s · contador e tom · sem internet",
                    url: Bundle.main.url(forResource: "Signal", withExtension: "mp4"), audioOnly: false),
        MediaSource(id: "local.audio", title: "Somente áudio", detail: "Mesmo clipe, sem imagem · testa o som do carro",
                    url: Bundle.main.url(forResource: "Signal", withExtension: "mp4"), audioOnly: true),
        MediaSource(id: "hls.basic", title: "HLS básico (Apple)", detail: "Stream de exemplo 16:9 · requer internet",
                    url: URL(string: "https://devstreaming-cdn.apple.com/videos/streaming/examples/bipbop_16x9/bipbop_16x9_variant.m3u8"),
                    audioOnly: false),
        MediaSource(id: "hls.adv", title: "HLS avançado (Apple)", detail: "fMP4 com várias qualidades · requer internet",
                    url: URL(string: "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_fmp4/master.m3u8"),
                    audioOnly: false),
    ]
}

@MainActor
final class MediaLab: ObservableObject {
    @Published var source: MediaSource?
    @Published var player: AVPlayer?
    @Published var playing = false
    @Published var external = false
    @Published var status = "Parado"
    @Published var problem: String?

    private var bag = Set<AnyCancellable>()
    private var commandTargets: [Any] = []

    func play(_ source: MediaSource) {
        stop()
        guard let url = source.url else {
            problem = "Arquivo de mídia ausente no app."
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: source.audioOnly ? .default : .moviePlayback)
            try session.setActive(true)
        } catch {
            problem = "Sessão de áudio: \(error.localizedDescription)"
            EventLog.shared.record(.media, "Falha na sessão de áudio", detail: error.localizedDescription, ok: false)
            return
        }
        let player = AVPlayer(url: url)
        player.allowsExternalPlayback = !source.audioOnly
        player.usesExternalPlaybackWhileExternalScreenIsActive = true
        self.player = player
        self.source = source
        problem = nil
        observe(player)
        setUpNowPlaying(source)
        player.play()
        EventLog.shared.record(.media, "Reprodução iniciada", detail: source.title)
    }

    func toggle() {
        guard let player else { return }
        if player.timeControlStatus == .paused { player.play() } else { player.pause() }
    }

    func stop() {
        player?.pause()
        player = nil
        source = nil
        playing = false
        external = false
        status = "Parado"
        bag.removeAll()
        let center = MPRemoteCommandCenter.shared()
        for target in commandTargets {
            center.playCommand.removeTarget(target)
            center.pauseCommand.removeTarget(target)
            center.togglePlayPauseCommand.removeTarget(target)
        }
        commandTargets.removeAll()
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func observe(_ player: AVPlayer) {
        player.publisher(for: \.timeControlStatus).receive(on: DispatchQueue.main).sink { [weak self] value in
            guard let self else { return }
            self.playing = value == .playing
            self.status = switch value {
            case .playing: "Reproduzindo"
            case .paused: "Pausado"
            case .waitingToPlayAtSpecifiedRate: "Carregando"
            @unknown default: "Desconhecido"
            }
            self.updateNowPlayingRate()
        }.store(in: &bag)

        player.publisher(for: \.isExternalPlaybackActive).receive(on: DispatchQueue.main).sink { [weak self] active in
            guard let self, active != self.external else { return }
            self.external = active
            EventLog.shared.record(.media, active ? "Reprodução externa ativa" : "Reprodução externa encerrada",
                                   detail: self.source?.title ?? "")
        }.store(in: &bag)

        player.publisher(for: \.currentItem?.status).receive(on: DispatchQueue.main).sink { [weak self] value in
            guard let self, value == .failed else { return }
            let message = player.currentItem?.error?.localizedDescription ?? "Falha ao carregar"
            self.problem = message
            EventLog.shared.record(.media, "Falha na reprodução", detail: message, ok: false)
        }.store(in: &bag)
    }

    /// Informações para a tela "Reproduzindo" do iPhone e, se o sistema permitir, da central.
    private func setUpNowPlaying(_ source: MediaSource) {
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: source.title,
            MPMediaItemPropertyArtist: "Drive Lab",
            MPNowPlayingInfoPropertyMediaType: source.audioOnly ? MPNowPlayingInfoMediaType.audio.rawValue : MPNowPlayingInfoMediaType.video.rawValue,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0,
        ]
        let center = MPRemoteCommandCenter.shared()
        commandTargets = [
            center.playCommand.addTarget { [weak self] _ in self?.player?.play(); return .success },
            center.pauseCommand.addTarget { [weak self] _ in self?.player?.pause(); return .success },
            center.togglePlayPauseCommand.addTarget { [weak self] _ in self?.toggle(); return .success },
        ]
    }

    private func updateNowPlayingRate() {
        guard var info = MPNowPlayingInfoCenter.default().nowPlayingInfo, let player else { return }
        info[MPNowPlayingInfoPropertyPlaybackRate] = Double(player.rate)
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = player.currentTime().seconds
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}

struct RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.prioritizesVideoDevices = true
        picker.activeTintColor = UIColor(DL.electric)
        picker.tintColor = .label
        return picker
    }
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

struct MediaView: View {
    @Environment(AppModel.self) private var model
    @StateObject private var lab = MediaLab()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    playerArea

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Eyebrow("Saída")
                            Text(model.audio.outputs.map(\.name).joined(separator: ", ").isEmpty ? "—" : model.audio.outputs.map(\.name).joined(separator: ", "))
                                .font(.subheadline.weight(.medium)).lineLimit(1)
                            Text(lab.external ? "Vídeo em tela externa (AirPlay)" : "Vídeo no iPhone")
                                .font(.caption).foregroundStyle(lab.external ? DL.electric : .secondary)
                        }
                        Spacer()
                        RoutePicker().frame(width: 44, height: 44)
                            .glassEffect(.regular.interactive(), in: .circle)
                    }

                    VStack(alignment: .leading, spacing: 0) {
                        Eyebrow("Fontes de teste").padding(.bottom, 8)
                        ForEach(MediaSource.all) { source in
                            Button { lab.play(source) } label: {
                                HStack(spacing: 14) {
                                    Image(systemName: source.audioOnly ? "waveform" : (source.id.hasPrefix("hls") ? "antenna.radiowaves.left.and.right" : "film"))
                                        .frame(width: 24).foregroundStyle(DL.electric)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(source.title).font(.subheadline.weight(.medium))
                                        Text(source.detail).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if lab.source == source {
                                        Image(systemName: lab.playing ? "speaker.wave.2.fill" : "pause.fill").foregroundStyle(DL.electric)
                                    }
                                }
                                .padding(.vertical, 12)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            Divider()
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Eyebrow("Como testar no carro")
                        Text("1. Com o veículo parado, toque em uma fonte.\n2. Abra o seletor AirPlay e anote se a central aparece como destino de vídeo.\n3. Compare o contador no iPhone e na central. Registre vídeo, só áudio ou nenhum destino no Laboratório.")
                            .font(.footnote).foregroundStyle(.secondary)
                        Text("Vídeo na tela do CarPlay exige veículo com o recurso \"video in car\" e o carro parado. Sem isso, o sistema mantém só o áudio. O app não contorna essa regra.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .padding(20)
            }
            .background(DL.canvas)
            .navigationTitle("Mídia")
            .onDisappear { lab.stop() }
        }
    }

    @ViewBuilder private var playerArea: some View {
        if let player = lab.player, let source = lab.source {
            VStack(alignment: .leading, spacing: 10) {
                if source.audioOnly {
                    HStack {
                        Image(systemName: "waveform").font(.largeTitle).foregroundStyle(DL.electric)
                        Text("Áudio em reprodução").font(.headline)
                    }
                    .frame(maxWidth: .infinity, minHeight: 120)
                    .background(DL.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                } else {
                    VideoPlayer(player: player)
                        .aspectRatio(16 / 9, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                HStack {
                    StatusDot(color: lab.playing ? DL.positive : DL.caution)
                    Text("\(lab.status) · \(source.title)").font(.caption.weight(.medium))
                    Spacer()
                    Button(lab.playing ? "Pausar" : "Continuar") { lab.toggle() }.font(.caption.weight(.semibold))
                    Button("Parar") { lab.stop() }.font(.caption.weight(.semibold))
                }
                if let problem = lab.problem { Text(problem).font(.caption).foregroundStyle(DL.negative) }
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: "play.rectangle").font(.system(size: 40, weight: .light)).foregroundStyle(DL.electric)
                Text("Escolha uma fonte").font(.title3.weight(.semibold))
                Text("O clipe local funciona sem internet e mostra um contador para comparar atrasos entre o iPhone e a central.")
                    .font(.footnote).foregroundStyle(.secondary)
                if let problem = lab.problem { Text(problem).font(.caption).foregroundStyle(DL.negative) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
