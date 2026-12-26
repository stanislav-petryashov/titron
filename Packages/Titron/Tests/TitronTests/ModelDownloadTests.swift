import Foundation
import Testing
@testable import Titron
@testable import TitronCore

/// A folder for the files and the settings of one test. A suite of defaults named by a path is a file there, not in ~/Library/Preferences.
@MainActor final class Sandbox {
    let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
    private(set) lazy var defaults = UserDefaults(suiteName: folder.appending(path: "settings").path)!

    init() throws { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
    deinit { try? FileManager.default.removeItem(at: folder) }

    /// Without free space a download that starts by mistake fails at once and never reaches the network.
    /// The choice is always given: without one it depends on the memory of the Mac.
    func models(_ chosen: Model, whole: [Model] = [], part: Model? = nil, downloads: Bool = false) throws -> ModelDownload {
        defaults.set(chosen.rawValue, forKey: "translator")
        defaults.set(downloads, forKey: "downloads")
        let models = ModelDownload(root: folder.appending(path: "models"), defaults: defaults, freeSpace: { 0 })
        for model in whole { try sparse(models.file(model), model.size) }
        if let part { try sparse(models.file(part).appendingPathExtension("part"), part.size / 3) }
        return ModelDownload(root: folder.appending(path: "models"), defaults: defaults, freeSpace: { 0 })
    }

    private func sparse(_ file: URL, _ size: Int) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: file.path, contents: nil)
        let handle = try FileHandle(forWritingTo: file)
        try handle.truncate(atOffset: UInt64(size))
        try handle.close()
    }
}

@MainActor struct ModelDownloadTests {
    private let sandbox = try! Sandbox()
    private let working: [Model] = [.gigaAM, .translatorE4B, .voices]
    private var isFailed: (ModelDownload.Row) -> Bool { { if case .failed = $0 { true } else { false } } }

    @Test func aRowTellsWhatIsOnTheDisk() throws {
        let nothing = try sandbox.models(.translatorE4B, whole: working)
        #expect(nothing.row(.translatorE4B) == .active)
        #expect(nothing.row(.translatorE2B) == .absent)
        #expect(!nothing.showsCommonRow)
        #expect(try sandbox.models(.translatorE4B, part: .translatorE2B).row(.translatorE2B) == .partial)
        #expect(try sandbox.models(.translatorE4B, whole: [.translatorE2B]).row(.translatorE2B) == .ready)
    }

    @Test func aFailedDownloadLeavesTheWorkingTranslator() throws {
        let session = Session(models: try sandbox.models(.translatorE4B, whole: working))
        func isUnchanged() -> Bool {
            isFailed(session.models.row(.translatorE2B)) && session.models.row(.translatorE4B) == .active && session.models.usable == .translatorE4B && !session.models.showsCommonRow
        }
        session.download(.translatorE2B)
        #expect(isUnchanged())
        session.use(.translatorE4B)
        #expect(isUnchanged(), "a click on the radio button that is on already")
        #expect(session.models.translator == .translatorE2B)
        session.download(.translatorE2B)
        #expect(isUnchanged(), "Try Again")

        session.cancelDownload()
        #expect(session.models.translator == .translatorE4B)
        #expect(session.models.state == .ready)
        #expect(session.models.row(.translatorE2B) == .absent)
        #expect(sandbox.defaults.string(forKey: "translator") == Model.translatorE4B.rawValue)
        #expect(!session.models.wasRunning)
        #expect(session.state == .stopped, "it does not start a stopped translation")
    }

    @Test(arguments: [false, true]) func theLaunchReturnsAChoiceThatIsNotDownloaded(downloads: Bool) throws {
        let session = Session(models: try sandbox.models(.translatorE2B, whole: working, part: .translatorE2B, downloads: downloads))
        #expect(session.models.translator == (downloads ? .translatorE2B : .translatorE4B))
        #expect(session.models.usable == .translatorE4B)
    }

    @Test func aPartOfAFailedDownloadCanBeDeleted() throws {
        let session = Session(models: try sandbox.models(.translatorE4B, whole: working, part: .translatorE2B))
        #expect(!session.canDelete(.translatorE4B))
        session.download(.translatorE2B)
        #expect(!session.canDelete(.translatorE4B))
        #expect(session.canDelete(.translatorE2B))
        session.delete(.translatorE2B)
        #expect(!FileManager.default.fileExists(atPath: Model.translatorE2B.folder(in: sandbox.folder.appending(path: "models")).path))
        #expect(session.models.translator == .translatorE4B)
        #expect(session.models.row(.translatorE4B) == .active)
        #expect(session.models.row(.translatorE2B) == .absent)
        #expect(!session.canDelete(.translatorE4B))
    }

    @Test func oneRowDownloadsWhatIsMissingForTheChosenTranslator() throws {
        #expect(try sandbox.models(.translatorE4B, whole: [.gigaAM, .translatorE4B]).showsCommonRow, "only the voices are missing")
        let empty = try Sandbox(), session = Session(models: try empty.models(.translatorE4B)), total = session.models.total
        #expect(session.models.showsCommonRow)
        session.use(.translatorE2B)
        #expect(session.models.total < total)
        #expect(session.models.state == .idle)
    }
}
