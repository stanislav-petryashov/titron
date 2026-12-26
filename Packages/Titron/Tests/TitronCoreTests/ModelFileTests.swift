import CryptoKit
import Foundation
import Synchronization
import Testing
import TitronCore

/// Serves `body` by ranges; every second request fails as if the connection broke.
private final class FlakyServer: URLProtocol, @unchecked Sendable {
    static let body = Data((0..<100_000).map { UInt8(truncatingIfNeeded: $0 &* 31) })
    static let ranges = Mutex<[String]>([])
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        let range = request.value(forHTTPHeaderField: "Range")!, bounds = range.dropFirst(6).split(separator: "-").map { Int($0)! }
        let count = Self.ranges.withLock { $0.append(range); return $0.count }
        if count.isMultiple(of: 2) { client?.urlProtocol(self, didFailWithError: URLError(.networkConnectionLost)); return }
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: 206, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        let middle = (bounds[0] + bounds[1]) / 2
        client?.urlProtocol(self, didLoad: Self.body[bounds[0]..<middle])
        Thread.sleep(forTimeInterval: 0.1)
        client?.urlProtocol(self, didLoad: Self.body[middle...bounds[1]])
        client?.urlProtocolDidFinishLoading(self)
    }
}

@Test func downloadContinuesAndRejectsDamage() async throws {
    let settings = URLSessionConfiguration.ephemeral
    settings.protocolClasses = [FlakyServer.self]
    let session = URLSession(configuration: settings), body = FlakyServer.body
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString), done = folder.appending(path: "part/weights.bin"), partial = folder.appending(path: "part/weights.bin.part")
    defer { try? FileManager.default.removeItem(at: folder) }
    let good = ModelFile(in: URL(string: "https://example.com")!, path: "part/weights.bin", size: body.count, sha256: SHA256.hash(data: body).map { String(format: "%02x", $0) }.joined())

    try FileManager.default.createDirectory(at: partial.deletingLastPathComponent(), withIntermediateDirectories: true)
    try body.prefix(30_000).write(to: partial)
    let progress = Mutex<[Int]>([])
    try await good.download(to: folder, session: session, step: 40_000, pause: .zero) { have in progress.withLock { $0.append(have) } }
    #expect(progress.withLock { $0.contains { 30_000 < $0 && $0 < 70_000 } && $0.max() == body.count }, "moves inside a step too")
    #expect(try Data(contentsOf: done) == body)
    #expect(FlakyServer.ranges.withLock { $0 } == ["bytes=30000-69999", "bytes=70000-99999", "bytes=70000-99999"])

    try FileManager.default.removeItem(at: done)
    try Data(repeating: 1, count: 30_000).write(to: partial)
    await #expect(throws: ModelFile.Failure.self) { try await good.download(to: folder, session: session, step: 40_000, pause: .zero) }
    #expect(!FileManager.default.fileExists(atPath: done.path) && !FileManager.default.fileExists(atPath: partial.path))
}

@Test func aDeletedModelLeavesTheOthers() throws {
    let root = URL.temporaryDirectory.appending(path: UUID().uuidString), files = FileManager.default
    defer { try? files.removeItem(at: root) }
    func write(_ count: Int, _ model: Model, _ name: String) throws {
        try files.createDirectory(at: model.folder(in: root), withIntermediateDirectories: true)
        try Data(count: count).write(to: model.folder(in: root).appending(path: name))
    }
    #expect(Model.translatorE2B.size(in: root) == 0)
    try write(3, .translatorE4B, Model.translatorE4B.file.path)
    try write(5, .translatorE2B, Model.translatorE2B.file.path + ".part")
    #expect(Model.translatorE4B.size(in: root) == 3)
    #expect(Model.translatorE2B.size(in: root) == 5)
    try Model.translatorE2B.delete(from: root)
    #expect(Model.translatorE2B.size(in: root) == 0)
    #expect(Model.translatorE4B.size(in: root) == 3)
}

@Test func timeLeftFollowsTheLastHalfMinute() {
    var pace = Pace()
    let start = ContinuousClock.now
    #expect(pace.secondsLeft(of: 1_000, have: 100, at: start) == nil)
    #expect(pace.secondsLeft(of: 1_000, have: 110, at: start + .seconds(1)) == nil)
    #expect(pace.secondsLeft(of: 1_000, have: 200, at: start + .seconds(10)) == 80)
    #expect(pace.secondsLeft(of: 1_000, have: 200, at: start + .seconds(45)) == nil)  // Nothing came for half a minute.
    #expect(pace.secondsLeft(of: 1_000, have: 600, at: start + .seconds(55)) == 10)  // Faster than at the start.
}

@Test func aCancelledCheckLeavesTheFileUnfinished() async throws {
    let folder = URL.temporaryDirectory.appending(path: UUID().uuidString), partial = folder.appending(path: "weights.bin.part"), body = Data(count: 1_000)
    defer { try? FileManager.default.removeItem(at: folder) }
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try body.write(to: partial)
    let file = ModelFile(in: URL(string: "https://example.com")!, path: "weights.bin", size: body.count, sha256: SHA256.hash(data: body).map { String(format: "%02x", $0) }.joined())
    let work = Task { withUnsafeCurrentTask { $0?.cancel() }; try await file.download(to: folder) }
    await #expect(throws: CancellationError.self) { try await work.value }
    #expect(FileManager.default.fileExists(atPath: partial.path))
}

@Test func theCheckOfALargeFileTakesLittleMemory() async throws {
    let folder = URL.temporaryDirectory.appending(path: UUID().uuidString), partial = folder.appending(path: "weights.bin.part"), size = 1_000_000_000
    defer { try? FileManager.default.removeItem(at: folder) }
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    FileManager.default.createFile(atPath: partial.path, contents: nil)
    let handle = try FileHandle(forWritingTo: partial)
    try handle.truncate(atOffset: UInt64(size))  // Takes no place on the disk.
    try handle.close()
    let before = Usage.now.peak
    await #expect(throws: ModelFile.Failure.self) { try await ModelFile(in: URL(string: "https://example.com")!, path: "weights.bin", size: size, sha256: "").download(to: folder) }
    #expect(Usage.now.peak - before < 0.3)
}
