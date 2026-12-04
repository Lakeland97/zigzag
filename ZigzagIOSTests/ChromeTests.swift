import Foundation
import Testing
@testable import ZigzagIOS

/// What the address bar offers while typing: library pages only, newest kept first, no duplicates.
struct ChromeSuggestionTests {
    private let example = Bookmark(title: "Example Guide",
                                   url: URL(string: "https://example.com/guide")!)
    private let docs = Bookmark(title: "Swift Docs",
                                url: URL(string: "https://docs.swift.org/")!)

    @Test func anEmptyQueryOffersNothing() {
        #expect(AddressSuggestions.make(query: "   ", bookmarks: [example], history: []).isEmpty)
    }

    @Test func matchesTitleHostAndAddress() {
        #expect(AddressSuggestions.make(query: "guide", bookmarks: [example], history: []).count == 1)
        #expect(AddressSuggestions.make(query: "example.com", bookmarks: [example], history: []).count == 1)
        #expect(AddressSuggestions.make(query: "docs.swift", bookmarks: [docs], history: []).count == 1)
        #expect(AddressSuggestions.make(query: "nothing", bookmarks: [example, docs], history: []).isEmpty)
    }

    @Test func bookmarksComeBeforeHistoryAndTheSamePageAppearsOnce() {
        let visit = Visit(title: "Example again", url: example.url)
        let suggestions = AddressSuggestions.make(query: "example",
                                                  bookmarks: [example],
                                                  history: [visit])
        #expect(suggestions.count == 1)
        #expect(suggestions[0].kind == .bookmark)
        #expect(suggestions[0].title == "Example Guide")
    }

    @Test func theListStopsAtItsLimit() {
        let bookmarks = (1...10).map {
            Bookmark(title: "Page \($0)", url: URL(string: "https://example.com/\($0)")!)
        }
        let suggestions = AddressSuggestions.make(query: "example", bookmarks: bookmarks, history: [], limit: 4)
        #expect(suggestions.count == 4)
    }
}

/// The plain-language failures the page state shows, rather than WebKit's own sentence.
struct ChromeErrorCopyTests {
    @Test func offlineGetsTheConnectionSentence() {
        #expect(PageErrorCopy.message(for: "The Internet connection appears to be offline.")
                == "Check your Wi-Fi or network connection, then try again.")
    }

    @Test func anUnknownFailureKeepsItsOwnWords() {
        let error = "Something only this page knows."
        #expect(PageErrorCopy.message(for: error) == error)
    }
}

/// Tab selection and order, the parts of the switcher that are rules rather than layout.
@MainActor
struct ChromeTabTests {
    @Test func nextAndPreviousWrapAround() {
        let model = BrowserModel()
        model.newTab()
        model.newTab()

        model.select(model.tabs[0])
        model.selectPrevious()
        #expect(model.selectedID == model.tabs[2].id)

        model.selectNext()
        #expect(model.selectedID == model.tabs[0].id)

        model.selectNext()
        #expect(model.selectedID == model.tabs[1].id)
    }

    @Test func commandNineChoosesTheLastTab() {
        let model = BrowserModel()
        model.newTab()
        model.newTab()

        model.selectTab(number: 9)
        #expect(model.selectedID == model.tabs.last?.id)

        model.selectTab(number: 2)
        #expect(model.selectedID == model.tabs[1].id)
    }

    @Test func dragAndNudgeReorderTabs() {
        let model = BrowserModel()
        model.newTab()
        model.newTab()
        let ids = model.tabs.map(\.id)

        model.moveTab(ids[0], before: ids[2])
        #expect(model.tabs.map(\.id) == [ids[1], ids[0], ids[2]])

        model.moveTab(ids[2], by: -1)
        #expect(model.tabs.map(\.id) == [ids[1], ids[2], ids[0]])
    }
}
