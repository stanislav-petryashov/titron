import Foundation
import Sparkle
import Testing
@testable import Titron

/// The calls are those of Sparkle, in its order. Nothing here starts it, so nothing goes to the network.
@MainActor struct UpdatesTests {
    private let sandbox = try! Sandbox()
    private let none = NSError(domain: SUSparkleErrorDomain, code: Int(SUError.noUpdateError.rawValue)), offline = URLError(.notConnectedToInternet) as NSError

    private func updates(_ version: String = "0.2.0") -> Updates { Updates(defaults: sandbox.defaults, version: version) }
    /// Sparkle gives no public way to make one, and Titron does not read it.
    private var state: SPUUserUpdateState { (SPUUserUpdateState.self as NSObject.Type).init() as! SPUUserUpdateState }

    private func answer(_ updates: Updates) -> SPUUserUpdateChoice? {
        var answer: SPUUserUpdateChoice?
        updates.showUpdateFound(with: .empty(), state: state) { answer = $0 }
        return answer
    }

    @Test func aFoundVersionIsKnownAfterARestartUntilItRuns() {
        let updates = updates()
        #expect(updates.found == nil)
        updates.remember("0.3.0")
        #expect(updates.found == "0.3.0")
        #expect(self.updates().found == "0.3.0")
        #expect(self.updates("0.3.0").found == nil)
        #expect(self.updates("0.10.0").found == nil, "the parts are numbers, not text")
        updates.remember("0.10.0")
        #expect(self.updates("0.9.0").found == "0.10.0")
    }

    @Test func nothingIsDownloadedWithoutAClick() {
        let updates = updates()
        #expect(answer(updates) == .dismiss, "found in the background")
        updates.showUserInitiatedUpdateCheck {}
        #expect(answer(updates) == .dismiss, "found by the opened window")
        updates.install()
        updates.showUserInitiatedUpdateCheck {}
        #expect(answer(updates) == .install)
        updates.finished(nil)
        #expect(answer(updates) == .dismiss, "one click is for one update")
    }

    @Test func theCheckTellsHowItEnded() {
        let updates = updates()
        updates.remember("0.3.0")
        updates.showUserInitiatedUpdateCheck {}
        #expect(updates.state == .checking)
        updates.finished(offline)
        #expect(updates.state == .failed(.check))
        #expect(updates.found == "0.3.0", "without a network nothing is known")
        updates.showUserInitiatedUpdateCheck {}
        updates.finished(none)
        #expect(updates.state == .latest)
        #expect(updates.found == nil)
        updates.showUserInitiatedUpdateCheck {}
        updates.finished(nil)
        #expect(updates.state == .idle)
    }

    @Test func aCheckInTheBackgroundChangesNothingInTheWindow() {
        let updates = updates()
        updates.finished(offline)
        #expect(updates.state == .idle)
    }

    @Test func theDownloadShowsItsPart() {
        let updates = updates()
        updates.showDownloadInitiated {}
        #expect(updates.state == .downloading(0))
        updates.showDownloadDidReceiveData(ofLength: 50)
        #expect(updates.state == .downloading(0), "the length is not known yet")
        updates.showDownloadDidReceiveExpectedContentLength(200)
        updates.showDownloadDidReceiveData(ofLength: 50)
        #expect(updates.state == .downloading(0.5))
        updates.showDownloadDidReceiveData(ofLength: 500)
        #expect(updates.state == .downloading(1), "the length can be wrong")
        updates.showDownloadInitiated {}
        #expect(updates.state == .downloading(0), "a second one begins anew")
    }

    @Test func aCancelledDownloadLeavesTheButton() {
        let updates = updates()
        var cancelled = false
        updates.remember("0.3.0")
        updates.showDownloadInitiated { cancelled = true }
        updates.cancel()
        #expect(cancelled)
        updates.dismissUpdateInstallation()
        updates.finished(nil)
        #expect(updates.state == .idle)
        #expect(updates.found == "0.3.0")
    }

    @Test func aFailedDownloadStaysOnTheScreen() {
        let updates = updates()
        var seen = false
        updates.showDownloadInitiated {}
        updates.showUpdaterError(offline) { seen = true }
        #expect(seen, "Sparkle waits for it")
        updates.dismissUpdateInstallation()
        updates.finished(offline)
        #expect(updates.state == .failed(.update))
    }

    @Test func aReadOnlyPlaceIsNamed() {
        for code in [SUError.runningFromDiskImageError, .runningTranslocated] {
            let updates = updates()
            updates.showUserInitiatedUpdateCheck {}
            updates.showUpdaterError(NSError(domain: SUSparkleErrorDomain, code: Int(code.rawValue))) {}
            #expect(updates.state == .failed(.place))
        }
    }

    @Test func titronRestartsOnlyAfterAClickAndOnce() {
        let updates = updates()
        var answers: [SPUUserUpdateChoice] = []
        updates.showReady { answers.append($0) }
        #expect(updates.state == .ready)
        #expect(answers.isEmpty)
        updates.look()
        #expect(updates.state == .ready, "the window was opened again")
        updates.restart()
        updates.restart()
        #expect(answers == [.install])
    }

    @Test func anUpdaterThatDidNotStartSaysSo() {
        let updates = updates()
        updates.look()
        #expect(updates.state == .failed(.check))
    }
}
