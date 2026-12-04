import Foundation
import Testing
@testable import ZigzagIOS

/// The shell's tab behaviour: which tab is showing, what the address bar says, and what Return loads.
///
/// Every page here is a `FakeWebPage`, so no test opens a web view or a socket.
@MainActor
struct BrowserModelTests {
    /// A model whose pages are all fakes.
    ///
    /// `BrowserModel` builds its first page inside `init`, before a test can install `makePage`. The factory goes in
    /// immediately, then that one tab is dropped and replaced, so everything the test touches is a fake and nothing
    /// is ever loaded.
    private func makeModel() -> BrowserModel {
        let model = BrowserModel()
        model.makePage = { FakeWebPage() }
        model.tabs = []
        model.selectedID = nil
        model.addressText = ""
        model.searchEngine = .duckDuckGo
        model.newTab()
        return model
    }

    private func page(of tab: Tab) -> FakeWebPage {
        tab.page as! FakeWebPage
    }

    // MARK: Tabs

    @Test func aNewTabIsSelected() {
        let model = makeModel()
        let first = model.selected

        let second = model.newTab()

        #expect(first != nil)
        #expect(model.tabs.count == 2)
        #expect(model.selectedID == second.id)
        #expect(model.selected?.id == second.id)
    }

    @Test func aNewTabLoadsTheAddressItWasGiven() {
        let model = makeModel()
        let url = URL(string: "https://example.com/a")!

        let tab = model.newTab(url: url)

        #expect(page(of: tab).loads == [url])
        #expect(tab.url == url)
        #expect(model.selectedID == tab.id)
    }

    @Test func closingTheSelectedTabShowsTheNextOne() {
        let model = makeModel()
        let first = model.selected!
        let second = model.newTab()
        let third = model.newTab()
        let secondPage = page(of: second)
        model.select(second)

        model.close(second)

        #expect(model.tabs.map(\.id) == [first.id, third.id])
        #expect(model.selectedID == third.id)
        #expect(model.selected?.page !== secondPage)
    }

    @Test func closingTheLastTabShowsTheOneBeforeIt() {
        let model = makeModel()
        let first = model.selected!
        let last = model.newTab()
        model.select(last)

        model.close(last)

        #expect(model.tabs.map(\.id) == [first.id])
        #expect(model.selectedID == first.id)
    }

    @Test func closingTheOnlyTabLeavesAFreshOne() {
        let model = makeModel()
        let only = model.selected!
        let onlyPage = page(of: only)

        model.close(only)

        #expect(model.tabs.count == 1)
        #expect(model.tabs[0].id != only.id)
        #expect(model.selectedID == model.tabs[0].id)
        #expect(model.tabs[0].page !== onlyPage)
        #expect(model.addressText == "")
    }

    @Test func closingAnotherTabKeepsTheSelectedOne() {
        let model = makeModel()
        let first = model.selected!
        let second = model.newTab()
        model.select(first)

        model.close(second)

        #expect(model.tabs.map(\.id) == [first.id])
        #expect(model.selectedID == first.id)
    }

    @Test func cyclingWrapsAround() {
        let model = makeModel()
        let first = model.selected!
        let second = model.newTab()
        let third = model.newTab()
        model.select(third)

        model.selectNext()
        #expect(model.selectedID == first.id, "next from the last tab is the first")

        model.selectPrevious()
        #expect(model.selectedID == third.id, "previous from the first tab is the last")

        model.select(third)
        model.selectPrevious()
        #expect(model.selectedID == second.id)

        model.select(first)
        model.selectNext()
        #expect(model.selectedID == second.id)
    }

    @Test func cyclingWithOneTabDoesNothing() {
        let model = makeModel()
        let only = model.selected!

        model.selectNext()
        model.selectPrevious()

        #expect(model.tabs.count == 1)
        #expect(model.selectedID == only.id)
    }

    // MARK: The address bar

    @Test func theAddressBarDoesNotOverwriteWhileTyping() {
        let model = makeModel()
        let url = URL(string: "https://example.com/page")!
        model.newTab(url: url)

        model.syncAddress()
        #expect(model.addressText == "https://example.com/page")

        model.isEditingAddress = true
        model.addressText = "example.org"
        model.syncAddress()
        #expect(model.addressText == "example.org", "what's being typed wins while the field has focus")

        model.isEditingAddress = false
        model.syncAddress()
        #expect(model.addressText == "https://example.com/page", "and the bar catches up once editing ends")
    }

    @Test func submittingAnAddressLoadsIt() {
        let model = makeModel()
        let tab = model.selected!
        let fake = page(of: tab)
        model.addressText = "example.com"
        model.isEditingAddress = true

        model.submitAddress()

        #expect(fake.loads == [URL(string: "https://example.com")!])
        #expect(tab.url == URL(string: "https://example.com")!)
        #expect(model.isEditingAddress == false)
        #expect(model.addressText == "https://example.com")
    }

    @Test func submittingAPhraseSearches() throws {
        let model = makeModel()
        let fake = page(of: model.selected!)
        model.addressText = "swift concurrency"
        model.isEditingAddress = true

        model.submitAddress()

        let loaded = try #require(fake.loads.first)
        #expect(loaded.host() == "duckduckgo.com")
        let components = try #require(URLComponents(url: loaded, resolvingAgainstBaseURL: false))
        #expect(components.queryItems?.first { $0.name == "q" }?.value == "swift concurrency")
        #expect(model.isEditingAddress == false)
    }

    @Test func submittingNothingDoesNothing() {
        let model = makeModel()
        let fake = page(of: model.selected!)

        model.addressText = "   "
        model.submitAddress()

        #expect(fake.loads.isEmpty)
    }

    // MARK: Find

    @Test func findingAsksTheSelectedPage() {
        let model = makeModel()
        let fake = page(of: model.selected!)

        model.findQuery = "needle"
        model.updateFind()

        #expect(fake.finds.count == 1)
        #expect(fake.finds[0].text == "needle")
        #expect(fake.finds[0].forward)

        model.findQuery = ""
        model.updateFind()
        #expect(fake.finds.count == 1, "an empty find is not a search")
    }

    // MARK: Page state

    @Test func aPageStateChangeReachesItsTab() {
        let model = makeModel()
        let tab = model.selected!
        let fake = page(of: tab)
        let url = URL(string: "https://example.com/story")!

        fake.url = url
        fake.title = "Story"
        fake.isLoading = true
        fake.estimatedProgress = 0.5
        fake.canGoBack = true
        fake.canGoForward = true
        fake.errorText = "Trouble"
        fake.fire()

        #expect(tab.url == url)
        #expect(tab.title == "Story")
        #expect(tab.isLoading)
        #expect(tab.progress == 0.5)
        #expect(tab.canGoBack)
        #expect(tab.canGoForward)
        #expect(tab.errorText == "Trouble")
    }
}
