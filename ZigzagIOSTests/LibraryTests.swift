import Foundation
import Testing
@testable import ZigzagIOS

@MainActor
private func freshLibrary() -> (LibraryStore, URL) {
    let file = FileManager.default.temporaryDirectory
        .appendingPathComponent("library-\(UUID().uuidString).json")
    return (LibraryStore(fileURL: file), file)
}

@MainActor
struct LibraryFolderTests {
    @Test func foldersHoldAndMoveBookmarks() {
        let (store, _) = freshLibrary()
        let work = store.addFolder(named: "Work")!
        let home = store.addFolder(named: "Home")!
        let url = URL(string: "https://example.com/one")!
        let bookmark = store.addBookmark(title: "One", url: url, folderID: work.id)

        #expect(store.bookmarks(in: work.id).map(\.id) == [bookmark.id])
        #expect(store.bookmarks(in: home.id).isEmpty)
        #expect(store.bookmarks(in: nil).isEmpty)

        store.moveBookmark(bookmark, to: home.id)
        #expect(store.bookmarks(in: work.id).isEmpty)
        #expect(store.bookmarks(in: home.id).map(\.id) == [bookmark.id])

        store.moveBookmark(store.bookmarks[0], to: nil)
        #expect(store.bookmarks(in: nil).map(\.id) == [bookmark.id])
        #expect(store.bookmarks(in: home.id).isEmpty)
    }

    @Test func folderNamesAreUniqueIgnoringCase() {
        let (store, _) = freshLibrary()
        let first = store.addFolder(named: "Work")!
        let second = store.addFolder(named: "  work  ")!
        #expect(first.id == second.id)
        #expect(store.folders.map(\.name) == ["Work"])
    }

    @Test func renamingAndDeletingAFolderKeepsItsBookmarks() {
        let (store, _) = freshLibrary()
        let folder = store.addFolder(named: "Reading")!
        let bookmark = store.addBookmark(title: "Example", url: URL(string: "https://example.com")!, folderID: folder.id)

        store.renameFolder(folder, to: "Later")
        #expect(store.folders.map(\.name) == ["Later"])

        store.deleteFolder(store.folders[0])
        #expect(store.folders.isEmpty)
        #expect(store.bookmarks.map(\.id) == [bookmark.id])
        #expect(store.bookmarks[0].folderID == nil)
        #expect(store.bookmarks(in: nil).count == 1)
    }

    @Test func foldersAndMembershipSurviveReload() {
        let (store, file) = freshLibrary()
        let folder = store.addFolder(named: "Work")!
        let bookmark = store.addBookmark(title: "Example", url: URL(string: "https://example.com")!, folderID: folder.id)

        let reloaded = LibraryStore(fileURL: file)
        #expect(reloaded.folders.count == 1)
        #expect(reloaded.folders.first?.id == folder.id)
        #expect(reloaded.folders.first?.name == "Work")
        #expect(reloaded.bookmarks.first?.id == bookmark.id)
        #expect(reloaded.bookmarks.first?.folderID == folder.id)
    }

    @Test func anOldFlatLibraryLoadsAndUpgrades() throws {
        let (_, file) = freshLibrary()

        struct LegacyBookmark: Encodable {
            let id: UUID
            let title: String
            let url: URL
            let added: Date
            let symbol: String?
        }
        struct LegacyVisit: Encodable {
            let id: UUID
            let title: String
            let url: URL
            let visited: Date
        }
        struct LegacyLibrary: Encodable {
            let bookmarks: [LegacyBookmark]
            let history: [LegacyVisit]
        }

        let bookmarkID = UUID()
        let legacy = LegacyLibrary(
            bookmarks: [
                LegacyBookmark(id: bookmarkID, title: "Old", url: URL(string: "https://old.example")!,
                               added: Date(timeIntervalSince1970: 100), symbol: nil)
            ],
            history: [
                LegacyVisit(id: UUID(), title: "Seen", url: URL(string: "https://seen.example")!,
                            visited: Date(timeIntervalSince1970: 200))
            ]
        )
        try JSONEncoder().encode(legacy).write(to: file)

        let store = LibraryStore(fileURL: file)
        #expect(store.folders.isEmpty)
        #expect(store.bookmarks.map(\.id) == [bookmarkID])
        #expect(store.bookmarks[0].folderID == nil)
        #expect(store.history.map(\.title) == ["Seen"])

        // Saving the upgraded shape keeps the old rows.
        _ = store.addFolder(named: "Later")
        let reloaded = LibraryStore(fileURL: file)
        #expect(reloaded.folders.map(\.name) == ["Later"])
        #expect(reloaded.bookmarks.map(\.id) == [bookmarkID])
        #expect(reloaded.history.map(\.title) == ["Seen"])
    }
}

@MainActor
struct BookmarkHTMLTests {
    private let sample = """
    <!DOCTYPE NETSCAPE-Bookmark-file-1>
    <DL><p>
        <DT><H3 PERSONAL_TOOLBAR_FOLDER="true">Bookmarks Bar</H3>
        <DL><p>
            <DT><A HREF="https://one.example/a?x=1&amp;y=2">One &amp; Only</A>
            <DT><H3>Work</H3>
            <DL><p>
                <DT><A HREF="https://two.example">Two &#39;quoted&#39;</A>
            </DL><p>
        </DL><p>
        <DT><H3>Other Bookmarks</H3>
        <DL><p>
            <DT><A HREF="https://three.example">Three</A>
        </DL><p>
    </DL><p>
    """

    @Test func readsNetscapeFoldersAndEntities() {
        let file = BookmarkHTML.parse(sample)
        #expect(file.bookmarks.count == 3)
        #expect(file.folders == ["Work"])

        #expect(file.bookmarks[0].title == "One & Only")
        #expect(file.bookmarks[0].url.absoluteString == "https://one.example/a?x=1&y=2")
        #expect(file.bookmarks[0].folder == nil)

        #expect(file.bookmarks[1].title == "Two 'quoted'")
        #expect(file.bookmarks[1].folder == "Work")

        #expect(file.bookmarks[2].title == "Three")
        #expect(file.bookmarks[2].folder == nil)
    }

    @Test func skipsReadingListsFeedsAndNonWebLinks() {
        let html = """
        <DL><p>
            <DT><H3 ID="com.apple.ReadingList">Reading List</H3>
            <DL><p>
                <DT><H3>Nested</H3>
                <DL><p>
                    <DT><A HREF="https://read.example">Read Later</A>
                </DL><p>
            </DL><p>
            <DT><A HREF="https://feed.example" FEEDURL="https://feed.example/rss">Feed</A>
            <DT><A HREF="javascript:alert(1)">Script</A>
            <DT><A HREF="https://kept.example">Kept</A>
        </DL><p>
        """
        let file = BookmarkHTML.parse(html)
        #expect(file.bookmarks.map(\.title) == ["Kept"])
        #expect(file.folders.isEmpty)
    }

    @Test func importCreatesFoldersAndRoundTripsThroughExport() {
        let (store, _) = freshLibrary()
        let summary = store.importBookmarks(BookmarkHTML.parse(sample))
        #expect(summary.added == 3)
        #expect(summary.skipped == 0)
        #expect(summary.foldersCreated == 1)
        #expect(store.folders.map(\.name) == ["Work"])
        #expect(store.bookmarks(in: store.folders[0].id).count == 1)

        let exported = BookmarkHTML.parse(store.bookmarksHTML())
        #expect(exported.bookmarks.count == 3)
        #expect(exported.folders == ["Work"])
        #expect(exported.bookmarks.filter { $0.folder == "Work" }.count == 1)

        let (copy, copyFile) = freshLibrary()
        let copied = copy.importBookmarks(exported)
        #expect(copied.added == 3)
        #expect(copy.folders.map(\.name) == store.folders.map(\.name))
        let copiedAddresses = copy.bookmarks.map(\.url.absoluteString).sorted()
        let originalAddresses = store.bookmarks.map(\.url.absoluteString).sorted()
        #expect(copiedAddresses == originalAddresses)
        #expect(copy.bookmarks(in: copy.folders[0].id).map(\.title) == ["Two 'quoted'"])

        // The imported library is on disk, and a second import adds nothing.
        let reloaded = LibraryStore(fileURL: copyFile)
        #expect(reloaded.bookmarks.count == 3)
        #expect(reloaded.folders.map(\.name) == ["Work"])

        let again = store.importBookmarks(exported)
        #expect(again.added == 0)
        #expect(again.skipped == 3)
    }

    @Test func emptyFoldersSurviveAnHTMLRoundTrip() {
        let (store, _) = freshLibrary()
        _ = store.addFolder(named: "Empty")
        let exported = BookmarkHTML.parse(store.bookmarksHTML())
        #expect(exported.bookmarks.isEmpty)
        #expect(exported.folders == ["Empty"])

        let (copy, _) = freshLibrary()
        copy.importBookmarks(exported)
        #expect(copy.folders.map(\.name) == ["Empty"])
    }
}

@MainActor
struct HistoryDayTests {
    private func utcCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    @Test func visitsGroupByDayNewestFirst() {
        let (store, _) = freshLibrary()
        let calendar = utcCalendar()
        let january1 = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 9))!
        let january2Morning = calendar.date(from: DateComponents(year: 2026, month: 1, day: 2, hour: 8))!
        let january2Evening = calendar.date(from: DateComponents(year: 2026, month: 1, day: 2, hour: 20))!

        store.record(title: "Older", url: URL(string: "https://older.example")!, at: january1)
        store.record(title: "Morning", url: URL(string: "https://morning.example")!, at: january2Morning)
        store.record(title: "Evening", url: URL(string: "https://evening.example")!, at: january2Evening)

        let days = store.historyDays(calendar: calendar)
        #expect(days.count == 2)
        #expect(days[0].date == calendar.startOfDay(for: january2Morning))
        #expect(days[0].visits.map(\.title) == ["Evening", "Morning"])
        #expect(days[1].date == calendar.startOfDay(for: january1))
        #expect(days[1].visits.map(\.title) == ["Older"])
    }

    @Test func searchMatchesTitlesAndAddresses() {
        let (store, _) = freshLibrary()
        let calendar = utcCalendar()
        let january1 = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 9))!
        let january2 = calendar.date(from: DateComponents(year: 2026, month: 1, day: 2, hour: 9))!

        store.record(title: "Swift Concurrency", url: URL(string: "https://developer.apple.com/swift")!, at: january2)
        store.record(title: "News", url: URL(string: "https://example.com/swift-tips")!, at: january1)

        let byTitle = store.historyDays(matching: "concurrency", calendar: calendar)
        #expect(byTitle.flatMap(\.visits).map(\.title) == ["Swift Concurrency"])

        let byAddress = store.historyDays(matching: "swift-tips", calendar: calendar)
        #expect(byAddress.flatMap(\.visits).map(\.title) == ["News"])

        let both = store.historyDays(matching: "swift", calendar: calendar)
        #expect(both.flatMap(\.visits).count == 2)
    }

    @Test func historyKeepsTheNewestFiveHundred() {
        let (store, _) = freshLibrary()
        for index in 0..<501 {
            store.record(title: "Page \(index)",
                         url: URL(string: "https://example.com/\(index)")!,
                         at: Date(timeIntervalSince1970: Double(index)))
        }
        #expect(store.history.count == 500)
        #expect(store.history.first?.title == "Page 500")
        #expect(!store.history.contains { $0.title == "Page 0" })
    }

    @Test func dayHeadingsNameTodayAndYesterday() {
        let calendar = utcCalendar()
        let now = calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12))!
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now)!

        #expect(HistoryDateLabel.title(for: now, calendar: calendar, now: now) == "Today")
        #expect(HistoryDateLabel.title(for: yesterday, calendar: calendar, now: now) == "Yesterday")
    }
}
