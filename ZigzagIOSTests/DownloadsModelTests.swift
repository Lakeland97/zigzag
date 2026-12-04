import Foundation
import Testing
@testable import ZigzagIOS

/// Downloads: the names files are given and the states a row moves through.
///
/// Everything here runs in a per-test temporary folder; nothing is fetched and nothing is left behind.
@MainActor
struct DownloadsModelTests {
    private func scratchFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("zigzag-downloads-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private func write(_ url: URL) throws {
        try Data().write(to: url)
    }

    // MARK: Names

    @Test func uniqueDestinationsCountUp() throws {
        let folder = try scratchFolder()
        defer { try? FileManager.default.removeItem(at: folder) }

        #expect(DownloadsModel.uniqueDestination(for: "file.torrent", in: folder).lastPathComponent == "file.torrent")

        try write(folder.appendingPathComponent("file.torrent"))
        #expect(DownloadsModel.uniqueDestination(for: "file.torrent", in: folder).lastPathComponent == "file 2.torrent")

        try write(folder.appendingPathComponent("file 2.torrent"))
        #expect(DownloadsModel.uniqueDestination(for: "file.torrent", in: folder).lastPathComponent == "file 3.torrent")
    }

    @Test func uniqueDestinationsHandleNamesWithoutAnExtension() throws {
        let folder = try scratchFolder()
        defer { try? FileManager.default.removeItem(at: folder) }

        try write(folder.appendingPathComponent("README"))
        #expect(DownloadsModel.uniqueDestination(for: "README", in: folder).lastPathComponent == "README 2")
    }

    // MARK: States

    @Test func aDownloadRunsFromBeginToFinish() throws {
        let folder = try scratchFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let model = DownloadsModel()
        let source = URL(string: "https://example.com/file.torrent")!

        let id = model.begin(filename: "file.torrent", sourceURL: source)

        #expect(model.items.count == 1)
        #expect(model.items[0].id == id)
        #expect(model.items[0].filename == "file.torrent")
        #expect(model.items[0].sourceURL == source)
        #expect(model.items[0].state == .downloading)
        #expect(model.items[0].progress == 0)
        #expect(model.items[0].fileURL == nil)

        model.update(id, progress: 0.4)
        #expect(model.items[0].progress == 0.4)

        let file = folder.appendingPathComponent("file.torrent")
        try write(file)
        model.finish(id, at: file)

        #expect(model.items[0].state == .finished)
        #expect(model.items[0].progress == 1)
        #expect(model.items[0].fileURL == file)
        #expect(model.file(for: model.items[0]) == file)
    }

    @Test func aFailedDownloadSaysWhy() {
        let model = DownloadsModel()
        let id = model.begin(filename: "file.zip", sourceURL: nil)

        model.fail(id, reason: "The network connection was lost.")

        #expect(model.items[0].state == .failed)
        #expect(model.items[0].failure == "The network connection was lost.")
        #expect(model.items[0].fileURL == nil)
    }

    @Test func cancellingTakesTheFileWithIt() throws {
        let folder = try scratchFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let model = DownloadsModel()
        let file = folder.appendingPathComponent("file.zip")
        try write(file)
        let id = model.begin(filename: "file.zip", sourceURL: nil)
        model.finish(id, at: file)

        model.cancel(id)

        #expect(model.items[0].state == .cancelled)
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test func removingAnItemDropsIt() {
        let model = DownloadsModel()
        let id = model.begin(filename: "file.bin", sourceURL: nil)

        model.remove(id)

        #expect(model.items.isEmpty)
    }

    // MARK: The file itself

    @Test func aFinishedFileIsOnlyShareableWhileItExists() throws {
        let folder = try scratchFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let model = DownloadsModel()
        let file = folder.appendingPathComponent("file.zip")
        try write(file)
        let id = model.begin(filename: "file.zip", sourceURL: nil)
        model.finish(id, at: file)

        #expect(model.file(for: model.items[0]) == file)

        try FileManager.default.removeItem(at: file)
        #expect(model.file(for: model.items[0]) == nil, "a row for a file deleted in Files has nothing to share")
    }
}
