import SwiftUI
import WidgetKit

@main
struct DriveLabApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(DL.electric)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var phase
    @State private var tab = AppTab.dashboard

    var body: some View {
        TabView(selection: $tab) {
            Tab("Painel", systemImage: "gauge.with.dots.needle.67percent", value: AppTab.dashboard) { DashboardView() }
            Tab("Widgets", systemImage: "square.grid.2x2", value: AppTab.widgets) { WidgetsView() }
            Tab("Navegador", systemImage: "safari", value: AppTab.browser) { BrowserView() }
            Tab("Mídia", systemImage: "play.rectangle", value: AppTab.media) { MediaView() }
            Tab("Laboratório", systemImage: "testtube.2", value: AppTab.lab) { LabView() }
        }
        .onChange(of: phase, initial: true) { _, newPhase in
            if newPhase == .active { model.becameActive() }
        }
    }
}

enum AppTab: Hashable { case dashboard, widgets, browser, media, lab }
