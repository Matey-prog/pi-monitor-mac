import Combine
import Foundation
import Sparkle

@MainActor
final class AppUpdater: ObservableObject {
    private let controller: SPUStandardUpdaterController

    init(automaticUpdatesEnabled: Bool) {
        controller = SPUStandardUpdaterController(startingUpdater: true,
                                                 updaterDelegate: nil,
                                                 userDriverDelegate: nil)
        setAutomaticUpdatesEnabled(automaticUpdatesEnabled)
    }

    func setAutomaticUpdatesEnabled(_ enabled: Bool) {
        controller.updater.automaticallyChecksForUpdates = enabled
        controller.updater.automaticallyDownloadsUpdates = enabled
    }

    func checkForUpdates() {
        controller.checkForUpdates(nil)
    }
}
