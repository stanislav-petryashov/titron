import AppKit
import Sparkle

/// New versions of the app. Sparkle looks for them once a day, and downloads, checks and installs one after a click.
@MainActor @Observable final class Updates: NSObject, SPUUpdaterDelegate, @MainActor SPUStandardUserDriverDelegate {
    /// A newer version, known also after a restart, before the next check.
    private(set) var found: String?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private(set) lazy var controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: self)

    init(defaults: UserDefaults = .standard, version: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") {
        self.defaults = defaults
        found = defaults.string(forKey: "foundVersion").flatMap { SUStandardVersionComparator.default.compareVersion($0, toVersion: version) == .orderedDescending ? $0 : nil }
    }

    func start() {
        // Titron 0.2.0 asked, and the stored "Don't Check" wins over Info.plist.
        if !controller.updater.automaticallyChecksForUpdates { controller.updater.automaticallyChecksForUpdates = true }
        controller.startUpdater()
    }

    func remember(_ version: String?) {
        found = version
        defaults.set(version, forKey: "foundVersion")
    }

    /// Also shows the update that was found in the background.
    func check() {
        NSApp.activate()
        controller.checkForUpdates(nil)
    }

    func chose(_ choice: SPUUserUpdateChoice) { if choice == .skip { remember(nil) } }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) { remember(item.displayVersionString) }
    /// Without a network nothing is known of the version found before.
    func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: any Error) {
        let error = error as NSError
        if error.domain == SUSparkleErrorDomain, error.code == Int(SUError.noUpdateError.rawValue) { remember(nil) }
    }
    func updater(_ updater: SPUUpdater, userDidMake choice: SPUUserUpdateChoice, forUpdate updateItem: SUAppcastItem, state: SPUUserUpdateState) { chose(choice) }

    // A window that opens by itself could cover a call, so the menu tells of the update instead.
    var supportsGentleScheduledUpdateReminders: Bool { true }
    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool { false }
}
