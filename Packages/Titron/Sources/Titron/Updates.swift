import AppKit
import Sparkle

/// New versions of the app. Sparkle downloads, checks and installs them, and asks at the second launch whether to look for them by itself.
@MainActor @Observable final class Updates: NSObject, SPUUpdaterDelegate, @MainActor SPUStandardUserDriverDelegate {
    private(set) var isAvailable = false
    /// Sparkle keeps the answer of the user, this is its copy for the settings.
    private(set) var checksByItself = false
    @ObservationIgnored private(set) lazy var controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: self)
    @ObservationIgnored private var observation: NSKeyValueObservation?

    func start() {
        controller.startUpdater()
        observation = controller.updater.observe(\.automaticallyChecksForUpdates, options: .initial) { [weak self] _, _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.checksByItself = self.controller.updater.automaticallyChecksForUpdates
            }
        }
    }

    func checkByItself(_ isOn: Bool) { controller.updater.automaticallyChecksForUpdates = isOn }

    /// Also shows the update that was found in the background.
    func check() {
        NSApp.activate()
        controller.checkForUpdates(nil)
    }

    func chose(_ choice: SPUUserUpdateChoice) { if choice == .skip { isAvailable = false } }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) { isAvailable = true }
    func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: any Error) { isAvailable = false }
    func updater(_ updater: SPUUpdater, userDidMake choice: SPUUserUpdateChoice, forUpdate updateItem: SUAppcastItem, state: SPUUserUpdateState) { chose(choice) }

    // A window that opens by itself could cover a call, so the menu tells of the update instead.
    var supportsGentleScheduledUpdateReminders: Bool { true }
    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool { false }
}
