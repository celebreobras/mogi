import SwiftUI
import WebKit
import Combine

/// Controla o WKWebView e publica seu estado para a interface.
@MainActor
final class WebModel: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    let view: WKWebView
    @Published var title = ""
    @Published var url: URL?
    @Published var progress = 0.0
    @Published var isLoading = false
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var error: String?

    private let browser = BrowserStore()

    override init() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.allowsPictureInPictureMediaPlayback = true
        config.allowsAirPlayForMediaPlayback = true
        config.websiteDataStore = .default()
        view = WKWebView(frame: .zero, configuration: config)
        super.init()
        view.navigationDelegate = self
        view.uiDelegate = self
        view.allowsBackForwardNavigationGestures = true
        view.isInspectable = true
        // Estado do WKWebView via KVO, entregue na fila principal.
        view.publisher(for: \.title).map { $0 ?? "" }.receive(on: DispatchQueue.main).assign(to: &$title)
        view.publisher(for: \.url).receive(on: DispatchQueue.main).assign(to: &$url)
        view.publisher(for: \.estimatedProgress).receive(on: DispatchQueue.main).assign(to: &$progress)
        view.publisher(for: \.isLoading).receive(on: DispatchQueue.main).assign(to: &$isLoading)
        view.publisher(for: \.canGoBack).receive(on: DispatchQueue.main).assign(to: &$canGoBack)
        view.publisher(for: \.canGoForward).receive(on: DispatchQueue.main).assign(to: &$canGoForward)
    }

    /// Interpreta o texto da barra: endereço ou pesquisa no Google.
    func open(_ input: String) {
        guard let target = BrowserStore.resolve(input) else {
            error = "Informe um endereço HTTPS ou um termo de pesquisa."
            return
        }
        error = nil
        view.load(URLRequest(url: target))
    }

    func clearWebsiteData() async {
        let store = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        await store.removeData(ofTypes: types, modifiedSince: .distantPast)
        EventLog.shared.record(.app, "Dados de sites apagados")
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let target = navigationAction.request.url else { return .cancel }
        let scheme = target.scheme?.lowercased() ?? ""
        if scheme == "https" || scheme == "about" || scheme == "blob" || scheme == "data" { return .allow }
        if scheme == "http", navigationAction.targetFrame?.isMainFrame ?? true,
           var parts = URLComponents(url: target, resolvingAgainstBaseURL: false) {
            parts.scheme = "https"
            if let secure = parts.url { webView.load(URLRequest(url: secure)) }
            return .cancel
        }
        EventLog.shared.record(.app, "Navegação bloqueada", detail: scheme, ok: false)
        return .cancel
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        error = nil
        if let current = webView.url?.absoluteString {
            browser.record(title: webView.title ?? "", url: current)
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        report(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        report(error)
    }

    private func report(_ error: Error) {
        let ns = error as NSError
        // Cancelamentos e interrupções por política não são erros para o usuário.
        if ns.code == NSURLErrorCancelled || (ns.domain == "WebKitErrorDomain" && ns.code == 102) { return }
        self.error = ns.localizedDescription
        EventLog.shared.record(.app, "Erro no navegador", detail: ns.localizedDescription, ok: false)
    }

    // MARK: WKUIDelegate

    /// Links que abririam nova janela (target=_blank) abrem na mesma aba.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
        return nil
    }
}

private struct WebContainer: UIViewRepresentable {
    let view: WKWebView
    func makeUIView(context: Context) -> WKWebView { view }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct BrowserView: View {
    @Environment(AppModel.self) private var model
    @StateObject private var web = WebModel()
    @State private var address = ""
    @State private var fullScreen = false
    @State private var showStart = true
    @State private var showHistory = false
    @State private var favorites: [Site] = []
    @FocusState private var editing: Bool

    private let browser = BrowserStore()

    var body: some View {
        VStack(spacing: 0) {
            if !fullScreen { addressBar }
            ZStack(alignment: .top) {
                WebContainer(view: web.view)
                    .ignoresSafeArea(edges: fullScreen ? .all : .bottom)
                if web.isLoading && web.progress < 1 {
                    ProgressView(value: web.progress).progressViewStyle(.linear).tint(DL.electric)
                }
                if showStart && !fullScreen {
                    StartPage(favorites: favorites, sites: model.config?.sites ?? []) { site in
                        go(site.url)
                    } remove: { site in
                        browser.removeFavorite(id: site.id)
                        favorites = browser.favorites
                    }
                    .transition(.opacity)
                }
            }
            if !fullScreen { toolbar }
        }
        .background(DL.canvas)
        .overlay(alignment: .topTrailing) {
            if fullScreen {
                Button {
                    withAnimation(.smooth) { fullScreen = false }
                } label: {
                    Image(systemName: "arrow.down.right.and.arrow.up.left").font(.body.weight(.semibold)).padding(12)
                }
                .glassEffect(.regular.interactive(), in: .circle)
                .padding(.trailing, 16)
                .padding(.top, 8)
                .accessibilityLabel("Sair da tela cheia")
            }
        }
        .statusBarHidden(fullScreen)
        .persistentSystemOverlays(fullScreen ? .hidden : .automatic)
        .toolbar(fullScreen ? .hidden : .automatic, for: .tabBar)
        .sheet(isPresented: $showHistory) { HistorySheet { go($0) } }
        .onAppear { favorites = browser.favorites }
        .onChange(of: web.url) { _, url in
            if !editing { address = url?.absoluteString ?? address }
            if url != nil { withAnimation(.smooth) { showStart = false } }
        }
    }

    private var addressBar: some View {
        VStack(spacing: 4) {
            HStack(spacing: 10) {
                Image(systemName: web.url?.scheme == "https" ? "lock.fill" : "magnifyingglass")
                    .font(.footnote).foregroundStyle(.secondary)
                TextField("Pesquisar no Google ou digitar endereço", text: $address)
                    .keyboardType(.webSearch)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .focused($editing)
                    .onSubmit { go(address) }
                if editing && !address.isEmpty {
                    Button { address = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .glassEffect(.regular, in: .capsule)
            if let error = web.error {
                Text(error).font(.caption).foregroundStyle(DL.negative).lineLimit(2)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private var toolbar: some View {
        HStack {
            toolButton("chevron.backward", "Voltar", enabled: web.canGoBack) { web.view.goBack() }
            toolButton("chevron.forward", "Avançar", enabled: web.canGoForward) { web.view.goForward() }
            toolButton(web.isLoading ? "xmark" : "arrow.clockwise", web.isLoading ? "Parar" : "Atualizar", enabled: web.url != nil) {
                if web.isLoading { web.view.stopLoading() } else { web.view.reload() }
            }
            toolButton(isFavorite ? "star.fill" : "star", "Favorito", enabled: web.url != nil) {
                guard let url = web.url?.absoluteString else { return }
                browser.toggleFavorite(title: web.title, url: url)
                favorites = browser.favorites
            }
            toolButton("square.grid.2x2", "Início", enabled: true) { withAnimation(.smooth) { showStart.toggle() } }
            toolButton("clock.arrow.circlepath", "Histórico", enabled: true) { showHistory = true }
            toolButton("arrow.up.left.and.arrow.down.right", "Tela cheia", enabled: web.url != nil) {
                editing = false
                withAnimation(.smooth) { fullScreen = true; showStart = false }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    private var isFavorite: Bool {
        guard let url = web.url?.absoluteString else { return false }
        return favorites.contains { $0.url == url } || browser.isFavorite(url)
    }

    private func toolButton(_ symbol: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.body.weight(.medium)).frame(maxWidth: .infinity, minHeight: 36)
        }
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private func go(_ input: String) {
        editing = false
        web.open(input)
        withAnimation(.smooth) { showStart = false }
    }
}

private struct StartPage: View {
    let favorites: [Site]
    let sites: [Site]
    let open: (Site) -> Void
    let remove: (Site) -> Void

    private let columns = [GridItem(.adaptive(minimum: 76), spacing: 16)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                section("Atalhos", BrowserStore.shortcuts + sites)
                if !favorites.isEmpty { section("Favoritos", favorites, removable: true) }
                Text("O navegador funciona no iPhone. A Apple não oferece template de navegador no CarPlay, nem com o carro parado.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(20)
        }
        .background(DL.canvas)
    }

    private func section(_ title: String, _ items: [Site], removable: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Eyebrow(title)
            LazyVGrid(columns: columns, alignment: .leading, spacing: 18) {
                ForEach(items) { site in
                    Button { open(site) } label: {
                        VStack(spacing: 8) {
                            Text(String(site.title.prefix(1)).uppercased())
                                .font(.title2.weight(.semibold))
                                .foregroundStyle(DL.deep)
                                .frame(width: 56, height: 56)
                                .background(DL.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(DL.hairline, lineWidth: 0.5))
                            Text(site.title).font(.caption).lineLimit(1).foregroundStyle(.primary)
                        }
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        if removable { Button("Remover dos favoritos", role: .destructive) { remove(site) } }
                    }
                }
            }
        }
    }
}

private struct HistorySheet: View {
    @Environment(\.dismiss) private var dismiss
    let open: (String) -> Void
    @State private var items = BrowserStore().history

    var body: some View {
        NavigationStack {
            List {
                if items.isEmpty {
                    Text("Nenhuma página visitada.").foregroundStyle(.secondary)
                }
                ForEach(items) { item in
                    Button {
                        open(item.url)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.title.isEmpty ? item.url : item.title).lineLimit(1)
                            Text("\(URL(string: item.url)?.host ?? item.url) · \(item.date.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    .foregroundStyle(.primary)
                }
            }
            .navigationTitle("Histórico")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fechar") { dismiss() } }
                ToolbarItem(placement: .destructiveAction) {
                    Button("Limpar", role: .destructive) {
                        BrowserStore().clearHistory()
                        items = []
                    }
                    .disabled(items.isEmpty)
                }
            }
        }
    }
}
