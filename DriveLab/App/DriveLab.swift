import SwiftUI
import WidgetKit
import AVKit
import WebKit

@main struct DriveLab: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                Dashboard().tabItem { Label("Trajeto", systemImage: "road.lanes") }
                Lab().tabItem { Label("Laboratório", systemImage: "slider.horizontal.3") }
            }.tint(Color(red: 0.02, green: 0.39, blue: 0.88))
        }
    }
}

struct Dashboard: View {
    @State private var place = Place.home
    @State private var report: Report?
    @State private var loading = false
    @State private var refresh = UUID()
    @State private var requested = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Picker("Local", selection: $place) {
                        ForEach(Place.allCases) { Text($0.id).tag($0) }
                    }.pickerStyle(.segmented)
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Label(place.id, systemImage: "mappin.and.ellipse").font(.headline)
                            Spacer()
                            if loading { ProgressView().tint(.white) }
                        }
                        if let r = report?.value {
                            HStack {
                                Text(r.degrees).font(.system(size: 76, weight: .medium, design: .rounded))
                                Spacer()
                                Image(systemName: r.condition.icon).font(.system(size: 48)).symbolRenderingMode(.hierarchical)
                            }.minimumScaleFactor(0.65)
                            Text(r.condition.title).font(.title2.bold())
                            Text("\(report?.offline == true ? "Em cache" : "Estimativa") · \(r.date.formatted(date: .abbreviated, time: .shortened))")
                                .font(.footnote).opacity(0.85)
                        } else {
                            Text(loading ? "Consultando clima…" : "Dados indisponíveis").font(.title2).frame(minHeight: 105)
                        }
                        Divider().overlay(.white.opacity(0.35))
                        Button { refresh = UUID() } label: {
                            Label("Atualizar clima", systemImage: "arrow.clockwise").font(.headline).frame(maxWidth: .infinity, minHeight: 36)
                        }.disabled(loading)
                    }.padding(22).foregroundStyle(.white)
                        .background(LinearGradient(colors: [Color(red: 0.03, green: 0.18, blue: 0.39), Color(red: 0.04, green: 0.39, blue: 0.82)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 26))
                    Text("Na central").font(.title3.bold())
                    VStack(alignment: .leading, spacing: 16) {
                        Label("Clima no trajeto", systemImage: "cloud.sun").font(.headline)
                        Text("Toque em Alternar no widget para consultar a outra cidade.")
                        Divider()
                        Label("Tempo na vaga", systemImage: "parkingsign.circle").font(.headline)
                        Text("Inicie a contagem ao estacionar e encerre antes de sair.")
                        Button {
                            WidgetCenter.shared.reloadAllTimelines()
                            requested = true
                        } label: {
                            Label(requested ? "Atualização solicitada" : "Solicitar atualização dos widgets", systemImage: "arrow.triangle.2.circlepath")
                        }.buttonStyle(.bordered)
                    }.font(.subheadline).padding(18).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22))
                    Link("Dados meteorológicos por Open-Meteo", destination: URL(string: "https://open-meteo.com/")!).font(.footnote)
                }.padding(20)
            }.background(Color(uiColor: .systemGroupedBackground))
                .navigationTitle("Drive Lab")
                .task(id: place.id + refresh.uuidString) {
                    let target = place
                    loading = true
                    report = Report(value: Weather.cached(target), offline: true)
                    let result = await Weather.load(target)
                    guard !Task.isCancelled, place == target else { return }
                    report = result
                    loading = false
                }
        }
    }
}

struct Lab: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Com o veículo estacionado") {
                    NavigationLink { MovieTest() } label: { Label("Teste de vídeo e AirPlay", systemImage: "airplayvideo") }
                    NavigationLink { Browser() } label: { Label("Navegador no iPhone", systemImage: "globe") }
                }
                Section("Instalação dos widgets") {
                    Text("1. Conecte o iPhone ao CarPlay da Tracker.")
                    Text("2. Abra Ajustes → Geral → CarPlay → seu veículo → Widgets e adicione os dois widgets do Drive Lab.")
                    Text("3. Na central, deslize para a direita até ver os widgets. Teste os botões com o veículo parado.")
                }
                Section("Sobre o teste") {
                    Text("A seleção da cidade no iPhone é independente do widget. O iOS controla quando as informações são atualizadas.")
                    Text("O projeto usa coordenadas fixas das duas regiões. Não acessa o GPS nem lê dados do veículo.")
                    Link("Open-Meteo · CC BY 4.0", destination: URL(string: "https://open-meteo.com/")!)
                }
            }.navigationTitle("Laboratório")
        }
    }
}

struct MovieTest: View {
    @State private var player: AVPlayer?
    @State private var problem = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let player {
                    VideoPlayer(player: player).aspectRatio(16/9, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 16))
                }
                if problem { Text("Não foi possível preparar a sessão de mídia.") }
                HStack {
                    Text("Saída de mídia").font(.headline)
                    Spacer()
                    Routes().frame(width: 48, height: 48)
                }
                Text("Dê play no clipe de 20 segundos e confira os destinos do AirPlay. A central precisa aceitar vídeo no carro. Uma saída de áudio não confirma suporte a vídeo.")
                Text("Use somente estacionado. O app não detecta a posição do câmbio.").foregroundStyle(.secondary)
            }.padding()
        }.navigationTitle("Vídeo").onAppear {
            guard let url = Bundle.main.url(forResource: "Signal", withExtension: "mp4") else { problem = true; return }
            do {
                let audio = AVAudioSession.sharedInstance()
                try audio.setCategory(.playback, mode: .moviePlayback)
                try audio.setActive(true)
                let item = AVPlayer(url: url)
                item.allowsExternalPlayback = true
                player = item
            } catch { problem = true }
        }.onDisappear {
            player?.pause()
            player = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}

struct Routes: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.prioritizesVideoDevices = true
        return picker
    }
    func updateUIView(_ view: AVRoutePickerView, context: Context) {}
}

struct Browser: View {
    @State private var address = "https://www.apple.com/br/"
    @State private var page = WKWebView(frame: .zero, configuration: WebPanel.config())
    @State private var error: String?
    var body: some View {
        VStack {
            HStack {
                TextField("https://", text: $address).keyboardType(.URL).autocorrectionDisabled()
                    .textInputAutocapitalization(.never).textFieldStyle(.roundedBorder).onSubmit(load)
                Button("Ir", action: load)
            }.padding(.horizontal)
            if let error { Text(error).font(.caption).foregroundStyle(.red) }
            WebPanel(page: page, address: $address, error: $error)
            HStack {
                Button("Voltar") { page.goBack() }
                Spacer()
                Button("Recarregar") { page.reload() }
                Spacer()
                Button("Avançar") { page.goForward() }
            }.padding()
        }.navigationTitle("Web no iPhone").navigationBarTitleDisplayMode(.inline)
    }
    func load() {
        var input = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if !input.contains("://") { input = "https://" + input }
        guard let url = URL(string: input), WebPanel.allowed(url) else {
            error = "Informe um endereço HTTPS válido."
            return
        }
        error = nil
        page.load(URLRequest(url: url))
    }
}

struct WebPanel: UIViewRepresentable {
    let page: WKWebView
    @Binding var address: String
    @Binding var error: String?
    static func config() -> WKWebViewConfiguration {
        let c = WKWebViewConfiguration()
        c.websiteDataStore = .nonPersistent()
        return c
    }
    static func allowed(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && !(url.host ?? "").isEmpty && url.user == nil && url.password == nil
    }
    func makeCoordinator() -> Delegate { Delegate(self) }
    func makeUIView(context: Context) -> WKWebView {
        page.navigationDelegate = context.coordinator
        page.allowsBackForwardNavigationGestures = true
        return page
    }
    func updateUIView(_ view: WKWebView, context: Context) {}
    final class Delegate: NSObject, WKNavigationDelegate {
        let panel: WebPanel
        init(_ panel: WebPanel) { self.panel = panel }
        func webView(_ view: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = action.request.url, WebPanel.allowed(url) else {
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
        func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
            panel.address = view.url?.absoluteString ?? ""
            panel.error = nil
        }
        func webView(_ view: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if (error as NSError).code != NSURLErrorCancelled { panel.error = error.localizedDescription }
        }
        func webView(_ view: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            panel.error = error.localizedDescription
        }
    }
}
