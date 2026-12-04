import Foundation
import Observation

/// A bookmark as the shell keeps it. The Mac app's `Bookmark` carries folders, tags, ordering and a bar; a phone's
/// library starts flat and can grow into the tree later.
struct Bookmark: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var url: URL
    var added = Date()
    var symbol: String?
}

/// One page visited, as history shows it.
struct Visit: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var url: URL
    var visited = Date()
}

/// Bookmarks and history, on disk as one small JSON file in the app's own container.
///
/// The Mac app has a `BookmarkStore` and a `HistoryStore` with SQLite, trees and sync. Neither compiles for iOS as it
/// stands (they reach for AppKit and the shared database); this is the smallest store with the same shape, so the UI
/// and the rest of the shell have something real to talk to.
@MainActor
@Observable
final class LibraryStore {
    static let shared = LibraryStore()

    private(set) var bookmarks: [Bookmark] = []
    private(set) var history: [Visit] = []

    @ObservationIgnored private let fileURL: URL

    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? Self.defaultFileURL
        load()
    }

    private static var defaultFileURL: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support.appendingPathComponent("Library.json")
    }

    // MARK: Bookmarks

    func isBookmarked(_ url: URL) -> Bool {
        bookmarks.contains { $0.url == url }
    }

    @discardableResult
    func addBookmark(title: String, url: URL) -> Bookmark {
        if let existing = bookmarks.first(where: { $0.url == url }) { return existing }
        let bookmark = Bookmark(title: title.isEmpty ? (url.host() ?? url.absoluteString) : title, url: url)
        bookmarks.insert(bookmark, at: 0)
        save()
        return bookmark
    }

    func removeBookmark(_ bookmark: Bookmark) {
        bookmarks.removeAll { $0.id == bookmark.id }
        save()
    }

    func toggleBookmark(title: String, url: URL) {
        if let existing = bookmarks.first(where: { $0.url == url }) {
            removeBookmark(existing)
        } else {
            addBookmark(title: title, url: url)
        }
    }

    // MARK: History

    func record(title: String, url: URL, at date: Date = Date()) {
        guard url.scheme?.lowercased().hasPrefix("http") == true else { return }
        // The same page visited again moves to the top rather than piling up.
        history.removeAll { $0.url == url }
        history.insert(Visit(title: title.isEmpty ? (url.host() ?? url.absoluteString) : title, url: url, visited: date), at: 0)
        if history.count > 500 { history.removeLast(history.count - 500) }
        save()
    }

    func removeVisit(_ visit: Visit) {
        history.removeAll { $0.id == visit.id }
        save()
    }

    func clearHistory() {
        history.removeAll()
        save()
    }

    // MARK: Disk

    private struct Stored: Codable {
        var bookmarks: [Bookmark]
        var history: [Visit]
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let stored = try? JSONDecoder().decode(Stored.self, from: data) else { return }
        bookmarks = stored.bookmarks
        history = stored.history
    }

    private func save() {
        let stored = Stored(bookmarks: bookmarks, history: history)
        guard let data = try? JSONEncoder().encode(stored) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
