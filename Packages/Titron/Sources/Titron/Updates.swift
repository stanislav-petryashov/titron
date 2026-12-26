import AppKit
import Sparkle

/// New versions of the app. Sparkle looks for them once a day, and downloads, checks and installs one after a click. All of it is seen in the window About Titron.
@MainActor @Observable final class Updates: NSObject, SPUUpdaterDelegate, SPUUserDriver {
    enum State: Equatable { case idle, checking, latest, downloading(Double), preparing, ready, restarting, failed(Failure) }
    /// `place`: Titron runs from the disk image or from where macOS does not let it change itself.
    enum Failure { case check, update, place }

    private(set) var state = State.idle
    /// A newer version, known also after a restart, before the next check.
    private(set) var found: String?
    let version: String
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private lazy var updater = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: self, delegate: self)
    @ObservationIgnored private var installs = false
    @ObservationIgnored private var expected: UInt64 = 0
    @ObservationIgnored private var received: UInt64 = 0
    @ObservationIgnored private var cancellation: (() -> Void)?
    @ObservationIgnored private var relaunch: ((SPUUserUpdateChoice) -> Void)?

    init(defaults: UserDefaults = .standard, version: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") {
        (self.defaults, self.version) = (defaults, version)
        found = defaults.string(forKey: "foundVersion").flatMap { SUStandardVersionComparator.default.compareVersion($0, toVersion: version) == .orderedDescending ? $0 : nil }
    }

    func start() {
        // Titron 0.2.0 asked, and the stored "Don't Check" wins over Info.plist.
        if !updater.automaticallyChecksForUpdates { updater.automaticallyChecksForUpdates = true }
        try? updater.start()  // `look` tells of a failure.
    }

    func remember(_ version: String?) {
        found = version
        defaults.set(version, forKey: "foundVersion")
    }

    func look() {
        switch state {
        case .idle, .latest, .failed: break
        case .checking, .downloading, .preparing, .ready, .restarting: return
        }
        // During a check in the background Sparkle does not begin another one, and that one answers.
        guard updater.canCheckForUpdates || updater.sessionInProgress else { return state = .failed(.check) }
        state = .checking
        updater.checkForUpdates()
    }

    /// Sparkle is asked again and gets the answer at once. A question left open would stop the daily checks.
    func install() {
        installs = true
        look()
    }

    func cancel() { cancellation?() }

    func restart() {
        relaunch?(.install)
        relaunch = nil
    }

    func finished(_ error: NSError?) {
        installs = false
        let isLatest = error?.domain == SUSparkleErrorDomain && error?.code == Int(SUError.noUpdateError.rawValue)
        if isLatest { remember(nil) }  // Without a network nothing is known of the version found before.
        if state == .checking { state = isLatest ? .latest : error == nil ? .idle : .failed(.check) }
    }

    // MARK: Sparkle tells

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        remember(item.displayVersionString)
        if state == .latest { state = .idle }
    }
    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: (any Error)?) { finished(error as NSError?) }

    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) { reply(SUUpdatePermissionResponse(automaticUpdateChecks: true, sendSystemProfile: false)) }
    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) { state = .checking }
    func showUpdateFound(with appcastItem: SUAppcastItem, state: SPUUserUpdateState, reply: @escaping (SPUUserUpdateChoice) -> Void) { reply(installs ? .install : .dismiss) }
    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {}
    func showUpdateNotFoundWithError(_ error: any Error, acknowledgement: @escaping () -> Void) { acknowledgement() }

    func showUpdaterError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        let error = error as NSError, places = [SUError.runningFromDiskImageError, .runningTranslocated].map { Int($0.rawValue) }
        let isPlace = error.domain == SUSparkleErrorDomain && places.contains(error.code)
        state = .failed(isPlace ? .place : state == .checking && !installs ? .check : .update)
        acknowledgement()
    }

    func showDownloadInitiated(cancellation: @escaping () -> Void) {
        (self.cancellation, expected, received) = (cancellation, 0, 0)
        state = .downloading(0)
    }
    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) { expected = expectedContentLength }
    func showDownloadDidReceiveData(ofLength length: UInt64) {
        received += length
        state = .downloading(expected == 0 ? 0 : min(1, Double(received) / Double(expected)))
    }
    func showDownloadDidStartExtractingUpdate() { state = .preparing }
    func showExtractionReceivedProgress(_ progress: Double) {}
    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) { (relaunch, state) = (reply, .ready) }
    func showInstallingUpdate(withApplicationTerminated applicationTerminated: Bool, retryTerminatingApplication: @escaping () -> Void) { state = .restarting }
    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) { acknowledgement() }

    /// An error stays on the screen, and `finished` ends a check.
    func dismissUpdateInstallation() {
        (cancellation, relaunch) = (nil, nil)
        switch state {
        case .downloading, .preparing, .ready, .restarting: state = .idle
        case .idle, .checking, .latest, .failed: break
        }
    }
}
