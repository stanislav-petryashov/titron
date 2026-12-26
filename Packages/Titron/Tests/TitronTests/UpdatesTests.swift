import Foundation
import Sparkle
import Testing
@testable import Titron

@MainActor final class UpdatesTests {
    private let suite = UUID().uuidString
    private lazy var defaults = UserDefaults(suiteName: suite)!

    isolated deinit { defaults.removePersistentDomain(forName: suite) }

    private func updates(_ version: String = "0.2.0") -> Updates { Updates(defaults: defaults, version: version) }

    @Test func aFoundUpdateOpensNoWindow() {
        #expect(!updates().standardUserDriverShouldHandleShowingScheduledUpdate(.empty(), andInImmediateFocus: true))
        #expect(updates().supportsGentleScheduledUpdateReminders)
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

    @Test func onlyASkippedVersionIsForgotten() {
        let updates = updates()
        updates.remember("0.3.0")
        updates.chose(.dismiss)
        updates.chose(.install)
        #expect(updates.found == "0.3.0")
        updates.chose(.skip)
        #expect(updates.found == nil)
        #expect(self.updates().found == nil)
    }

    @Test func aFailedCheckForgetsNothing() {
        let updates = updates(), updater = updates.controller.updater
        updates.remember("0.3.0")
        updates.updaterDidNotFindUpdate(updater, error: URLError(.notConnectedToInternet))
        #expect(updates.found == "0.3.0")
        updates.updaterDidNotFindUpdate(updater, error: NSError(domain: SUSparkleErrorDomain, code: 1001))
        #expect(updates.found == nil)
    }
}
