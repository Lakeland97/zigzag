import Foundation
import Observation

/// A one-level folder of bookmarks. The Mac app nests its sidebar folders; a phone's library is deliberately flat,
/// so a folder is a name and the bookmarks that point at it.
struct BookmarkFolder: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var added = Date()
}

/// A bookmark as the shell keeps it: a page, a title, and the folder it is filed in, if any.
struct Bookmark: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var url: URL
    var added = Date()
    var symbol: String?
    /// Nil means the top level (what the folder menu calls Unfiled). Old, flat `Library.json` files decode with nil
    /// here, which is exactly the migration: every bookmark keeps its place in the All view.
    var folderID: UUID?
}

/// One page visited, as history shows it.
struct Visit: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var url: URL
    var visited = Date()
}

/// History on one calendar day, newest visit first.
struct HistoryDay: Identifiable, Equatable {
    /// The start of the day, in the calendar that grouped the visits.
    let date: Date
    let visits: [Visit]
    var id: Date { date }
}

/// What an import added, skipped, and created.
struct BookmarkImportSummary: Equatable {
    var added = 0
    var skipped = 0
    var foldersCreated = 0

    /// A sentence for the import alert.
    var message: String {
        var parts: [String] = []
        if added > 0 {
            parts.append(added == 1
                         ? String(localized: "1 bookmark added", comment: "Bookmark import result, singular.")
                         : String(localized: "\(added) bookmarks added", comment: "Bookmark import result; the count is more than one."))
        }
        if foldersCreated > 0 {
            parts.append(foldersCreated == 1
                         ? String(localized: "1 folder created", comment: "Bookmark import result, singular.")
                         : String(localized: "\(foldersCreated) folders created", comment: "Bookmark import result; the count is more than one."))
        }
        if skipped > 0 {
            parts.append(skipped == 1
                         ? String(localized: "1 already saved", comment: "Bookmark import result, singular.")
                         : String(localized: "\(skipped) already saved", comment: "Bookmark import result; the count is more than one."))
        }
        guard !parts.isEmpty else { return String(localized: "Nothing new to import.", comment: "Bookmark import result when the file added nothing.") }
        return parts.joined(separator: ", ") + "."
    }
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
    private(set) var folders: [BookmarkFolder] = []
    private(set) var history: [Visit] = []

    @ObservationIgnored private let fileURL: URL

    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? Self.defaultFileURL
        // Application Support does not exist in a fresh container; without this every save failed silently.
        try? FileManager.default.createDirectory(at: self.fileURL.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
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

    func folder(_ id: UUID?) -> BookmarkFolder? {
        guard let id else { return nil }
        return folders.first { $0.id == id }
    }

    /// The bookmarks filed directly in a folder, or at the top level when `folderID` is nil.
    func bookmarks(in folderID: UUID?) -> [Bookmark] {
        bookmarks.filter { $0.folderID == folderID }
    }

    @discardableResult
    func addBookmark(title: String, url: URL, folderID: UUID? = nil) -> Bookmark {
        if let existing = bookmarks.first(where: { $0.url == url }) { return existing }
        let bookmark = Bookmark(title: title.isEmpty ? (url.host() ?? url.absoluteString) : title,
                                url: url,
                                folderID: folderID.flatMap { folder($0)?.id })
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

    // MARK: Folders

    /// Adds a folder unless one of that name (ignoring case) is already there.
    @discardableResult
    func addFolder(named name: String) -> BookmarkFolder? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let existing = folders.first(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            return existing
        }
        let folder = BookmarkFolder(name: trimmed)
        folders.append(folder)
        save()
        return folder
    }

    func renameFolder(_ folder: BookmarkFolder, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !folders.contains(where: { $0.id != folder.id && $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }),
              let index = folders.firstIndex(where: { $0.id == folder.id }) else { return }
        folders[index].name = trimmed
        save()
    }

    /// Deletes the folder, not what is in it: its bookmarks stay in the library, unfiled.
    func deleteFolder(_ folder: BookmarkFolder) {
        for index in bookmarks.indices where bookmarks[index].folderID == folder.id {
            bookmarks[index].folderID = nil
        }
        folders.removeAll { $0.id == folder.id }
        save()
    }

    /// Files a bookmark in a folder, or at the top level when `folderID` is nil.
    func moveBookmark(_ bookmark: Bookmark, to folderID: UUID?) {
        guard let index = bookmarks.firstIndex(where: { $0.id == bookmark.id }) else { return }
        let destination = folderID.flatMap { folder($0)?.id }
        bookmarks[index].folderID = destination
        save()
    }

    // MARK: Import and export

    /// Adds a parsed file, creating every folder it names (including empty ones). A page already in the library is
    /// counted as skipped.
    @discardableResult
    func importBookmarks(_ file: ParsedBookmarkFile) -> BookmarkImportSummary {
        var summary = BookmarkImportSummary()
        var folderIDs: [String: UUID] = [:]
        for folder in folders { folderIDs[folder.name.lowercased()] = folder.id }

        func folderID(named rawName: String) -> UUID? {
            let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return nil }
            let key = name.lowercased()
            if let existing = folderIDs[key] { return existing }
            let folder = BookmarkFolder(name: name)
            folders.append(folder)
            folderIDs[key] = folder.id
            summary.foldersCreated += 1
            return folder.id
        }

        for name in file.folders { _ = folderID(named: name) }

        for entry in file.bookmarks {
            let destination = entry.folder.flatMap { folderID(named: $0) }
            guard !bookmarks.contains(where: { $0.url == entry.url }) else {
                summary.skipped += 1
                continue
            }
            let title = entry.title.isEmpty ? (entry.url.host() ?? entry.url.absoluteString) : entry.title
            bookmarks.insert(Bookmark(title: title, url: entry.url, folderID: destination), at: 0)
            summary.added += 1
        }
        save()
        return summary
    }

    /// This library as a Netscape bookmarks file every browser can import.
    func bookmarksHTML() -> String {
        BookmarkHTML.export(folders: folders, bookmarks: bookmarks)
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

    /// History matching a title or address, grouped into days newest first.
    func historyDays(matching query: String = "", calendar: Calendar = .current) -> [HistoryDay] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = search.isEmpty ? history : history.filter {
            $0.title.localizedCaseInsensitiveContains(search) || $0.url.absoluteString.localizedCaseInsensitiveContains(search)
        }
        let grouped = Dictionary(grouping: matches) { calendar.startOfDay(for: $0.visited) }
        return grouped.keys.sorted(by: >).map { day in
            HistoryDay(date: day, visits: grouped[day, default: []].sorted { $0.visited > $1.visited })
        }
    }

    // MARK: Disk

    private struct Stored: Codable {
        var bookmarks: [Bookmark]
        var history: [Visit]
        /// Absent in libraries written before folders existed; that is a valid, flat library.
        var folders: [BookmarkFolder]?
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let stored = try? JSONDecoder().decode(Stored.self, from: data) else { return }
        bookmarks = stored.bookmarks
        history = stored.history
        folders = stored.folders ?? []
        // A folder deleted by hand from JSON leaves no dangling ids in the UI.
        let known = Set(folders.map(\.id))
        for index in bookmarks.indices where bookmarks[index].folderID.map({ !known.contains($0) }) == true {
            bookmarks[index].folderID = nil
        }
    }

    private func save() {
        let stored = Stored(bookmarks: bookmarks, history: history, folders: folders)
        guard let data = try? JSONEncoder().encode(stored) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

/// Day headings for the history list: Today and Yesterday by name, then the date.
enum HistoryDateLabel {
    static func title(for day: Date, calendar: Calendar = .current, now: Date = Date()) -> String {
        if calendar.isDate(day, inSameDayAs: now) {
            return String(localized: "Today", comment: "A history group heading for the current day.")
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now)),
           calendar.isDate(day, inSameDayAs: yesterday) {
            return String(localized: "Yesterday", comment: "A history group heading for the day before today.")
        }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: day)
    }
}
