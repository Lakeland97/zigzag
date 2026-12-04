import Foundation
import Testing
@testable import ZigzagIOS

/// What the address bar does with what's typed, which is the one piece of behaviour a browser cannot get wrong.
struct AddressEntryTests {
    @Test func anAddressWithASchemeLoads() {
        #expect(AddressEntry.parse("https://example.com/a") == .url(URL(string: "https://example.com/a")!))
        #expect(AddressEntry.parse("about:blank") == .url(URL(string: "about:blank")!))
    }

    @Test func aHostWithoutASchemeGetsHTTPS() {
        #expect(AddressEntry.parse("example.com") == .url(URL(string: "https://example.com")!))
        #expect(AddressEntry.parse("www.example.com/path") == .url(URL(string: "https://www.example.com/path")!))
    }

    @Test func aPhraseSearches() {
        let entry = AddressEntry.parse("swift concurrency", engine: .duckDuckGo)
        guard case .url(let url) = entry else { return #expect(Bool(false), "expected a search URL") }
        #expect(url.host() == "duckduckgo.com")
        #expect(url.query()?.contains("q=swift") == true)
    }

    @Test func nothingIsNothing() {
        #expect(AddressEntry.parse("   ") == .empty)
    }
}

@MainActor
struct LibraryStoreTests {
    private func freshStore() -> LibraryStore {
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent("library-\(UUID().uuidString).json")
        return LibraryStore(fileURL: file)
    }

    @Test func bookmarksAddOnceAndRoundTrip() throws {
        let store = freshStore()
        let url = URL(string: "https://example.com")!
        store.addBookmark(title: "Example", url: url)
        store.addBookmark(title: "Again", url: url)
        #expect(store.bookmarks.count == 1)
        #expect(store.isBookmarked(url))
        store.removeBookmark(store.bookmarks[0])
        #expect(store.bookmarks.isEmpty)
    }

    @Test func historyKeepsTheNewestVisitPerPage() {
        let store = freshStore()
        let url = URL(string: "https://example.com")!
        store.record(title: "First", url: url, at: Date(timeIntervalSince1970: 1))
        store.record(title: "Second", url: url, at: Date(timeIntervalSince1970: 2))
        #expect(store.history.count == 1)
        #expect(store.history[0].title == "Second")
    }

    @Test func historyIgnoresWhatCanNotBeVisited() {
        let store = freshStore()
        store.record(title: "Nothing", url: URL(string: "about:blank")!)
        #expect(store.history.isEmpty)
    }
}
