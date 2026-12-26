import Sparkle
import Testing
@testable import Titron

@MainActor struct UpdatesTests {
    private let updates = Updates(), update = SUAppcastItem.empty()

    @Test func aFoundUpdateOpensNoWindow() {
        #expect(!updates.standardUserDriverShouldHandleShowingScheduledUpdate(update, andInImmediateFocus: true))
        #expect(updates.supportsGentleScheduledUpdateReminders)
    }

    @Test func theMenuTellsOfAnUpdateUntilItIsSkippedOrGone() {
        let updater = updates.controller.updater
        #expect(!updates.isAvailable)
        updates.updater(updater, didFindValidUpdate: update)
        #expect(updates.isAvailable)
        updates.chose(.dismiss)
        #expect(updates.isAvailable)
        updates.chose(.skip)
        #expect(!updates.isAvailable)
        updates.updater(updater, didFindValidUpdate: update)
        updates.updaterDidNotFindUpdate(updater, error: CocoaError(.featureUnsupported))
        #expect(!updates.isAvailable)
    }
}
