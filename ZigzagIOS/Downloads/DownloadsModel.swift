import Foundation
import Observation
import WebKit

/// Downloads on iOS: the same record a Mac shows in its panel, but the file goes where the sandbox allows — the
/// app's Documents folder, which the Files app can see, and from there the share sheet can send it anywhere.
///
/// The Mac app's `DownloadManager` is built around `WKDownload` plus a Downloads folder the sandbox grants by
/// entitlement. iOS has no such folder; this keeps the shape (items, progress, finished) and changes the place.
@MainActor
@Observable
final class DownloadsModel {
    static let shared = DownloadsModel()

    struct Item: Identifiable {
        let id = UUID()
        var filename: String
        var sourceURL: URL?
        var progress: Double = 0
        var state: State = .downloading
        var fileURL: URL?
        var failure: String?

        enum State: Equatable { case downloading, finished, failed, cancelled }
    }

    private(set) var items: [Item] = []
    /// Where the file is being written, until it's finished.
    @ObservationIgnored private var destinations: [UUID: URL] = [:]
    /// A download that hasn't been given a file yet, keyed by the name it suggested.
    @ObservationIgnored private var pending: [String: UUID] = [:]

    /// The folder the Files app shows under On My iPhone › Zigzag.
    static var folder: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("Downloads", isDirectory: true)
    }

    static func ensureFolder() -> URL {
        let folder = folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    init() {
        _ = Self.ensureFolder()
    }

    // MARK: WKDownload

    /// `WKDownload` asks where to put the file. Answer in the app's Downloads folder, unique.
    func destination(suggestedFilename: String, sourceURL: URL? = nil) -> URL? {
        let folder = Self.ensureFolder()
        let destination = Self.uniqueDestination(for: suggestedFilename, in: folder)
        let id = begin(filename: destination.lastPathComponent, sourceURL: sourceURL)
        destinations[id] = destination
        pending[destination.lastPathComponent] = id
        return destination
    }

    func begin(filename: String, sourceURL: URL?) -> UUID {
        let item = Item(filename: filename, sourceURL: sourceURL)
        items.insert(item, at: 0)
        return item.id
    }

    func update(_ id: UUID, progress: Double) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].progress = progress
    }

    func finish(_ id: UUID, at file: URL?) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].state = .finished
        items[index].progress = 1
        items[index].fileURL = file
        destinations[id] = nil
        if let name = file?.lastPathComponent { pending[name] = nil }
    }

    func fail(_ id: UUID, reason: String) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].state = .failed
        items[index].failure = reason
        destinations[id] = nil
    }

    func cancel(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].state = .cancelled
        if let file = items[index].fileURL { try? FileManager.default.removeItem(at: file) }
        destinations[id] = nil
    }

    func remove(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items.remove(at: index)
        destinations[id] = nil
    }

    func file(for item: Item) -> URL? {
        guard let file = item.fileURL, FileManager.default.fileExists(atPath: file.path) else { return nil }
        return file
    }

    /// A name that doesn't overwrite what's there, as the Mac app's save path does.
    static func uniqueDestination(for name: String, in folder: URL) -> URL {
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        var candidate = folder.appendingPathComponent(name)
        var counter = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            let numbered = ext.isEmpty ? "\(base) \(counter)" : "\(base) \(counter).\(ext)"
            candidate = folder.appendingPathComponent(numbered)
            counter += 1
        }
        return candidate
    }
}
