import SwiftUI
#if os(macOS)
import AppKit
#endif

@main
struct PiMonitorApp: App {
    @StateObject private var settings: SettingsStore
    @StateObject private var model: MonitorViewModel
    @StateObject private var updater: AppUpdater
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab = 0

    init() {
        let store = SettingsStore()
        let updaterController = AppUpdater(automaticUpdatesEnabled: store.automaticUpdatesEnabled)
        _settings = StateObject(wrappedValue: store)
        _model = StateObject(wrappedValue: MonitorViewModel(settings: store))
        _updater = StateObject(wrappedValue: updaterController)
    }

    var body: some Scene {
        WindowGroup {
            TabView(selection: $selectedTab) {
                OverviewView(model: model).tabItem { Label("Огляд", systemImage: "gauge.with.dots.needle.67percent") }.tag(0)
                PerformanceView(model: model).tabItem { Label("Продуктивність", systemImage: "chart.xyaxis.line") }.tag(1)
                ServicesView(model: model).tabItem { Label("Служби", systemImage: "server.rack") }.tag(2)
                SettingsView().tabItem { Label("Налаштування", systemImage: "gearshape") }.tag(3)
            }
#if os(macOS)
            .frame(minWidth: 900, minHeight: 620)
            .background {
                WindowMinimumSizeEnforcer(minimumSize: NSSize(width: 900, height: 620))
                    .frame(width: 1, height: 1)
                    .opacity(0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .background {
                WindowTitleUpdater(title: model.deviceTitle)
                    .frame(width: 1, height: 1)
                    .opacity(0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
#endif
            .tint(.blue)
            .task(id: "\(scenePhase)-\(selectedTab)-\(settings.refreshSeconds)") {
                guard scenePhase == .active, selectedTab == 0 else { return }
                while !Task.isCancelled {
                    await model.refresh(showProgress: model.metrics == nil)
                    do { try await Task.sleep(for: .seconds(model.automaticRefreshDelay(preferredInterval: settings.refreshSeconds))) }
                    catch { return }
                }
            }
            .environmentObject(settings)
            .environmentObject(updater)
            .environment(\.locale, settings.locale)
        }
#if os(macOS)
        .defaultSize(width: 1100, height: 760)
        .windowResizability(.contentSize)
#endif
    }
}

#if os(macOS)
private struct WindowMinimumSizeEnforcer: NSViewRepresentable {
    let minimumSize: NSSize

    func makeNSView(context: Context) -> EnforcingView {
        let view = EnforcingView()
        view.minimumSize = minimumSize
        return view
    }

    func updateNSView(_ view: EnforcingView, context: Context) {
        view.minimumSize = minimumSize
        view.enforceMinimumSize()
    }

    final class EnforcingView: NSView {
        var minimumSize = NSSize(width: 900, height: 620)

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            enforceMinimumSize()
        }

        func enforceMinimumSize() {
            guard let window else { return }
            window.minSize = minimumSize

            var frame = window.frame
            let width = max(frame.width, minimumSize.width)
            let height = max(frame.height, minimumSize.height)
            guard width != frame.width || height != frame.height else { return }

            frame.origin.y -= height - frame.height
            frame.size = NSSize(width: width, height: height)
            window.setFrame(frame, display: true, animate: false)
        }
    }
}

private struct WindowTitleUpdater: NSViewRepresentable {
    let title: String

    func makeNSView(context: Context) -> TitleView {
        let view = TitleView()
        view.title = title
        return view
    }

    func updateNSView(_ view: TitleView, context: Context) {
        view.title = title
        view.updateWindowTitle()
    }

    final class TitleView: NSView {
        var title = "Raspberry Pi" {
            didSet { updateWindowTitle() }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            updateWindowTitle()
        }

        func updateWindowTitle() {
            guard let window, window.title != title else { return }
            window.title = title
        }
    }
}
#endif
