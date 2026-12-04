import Foundation
import Observation

/// The iPhone/iPad shell's browser state: its tabs, which one is showing, and what the address bar holds.
///
/// The Mac app's equivalent is spread across `TabManager`, `BrowserWindowController` and the sidebar. On iOS there is
/// one scene's worth of state, and a tab is a page plus the chrome's copy of its title and address.
@MainActor
@Observable
final class BrowserModel {
    var tabs: [Tab] = []
    var selectedID: Tab.ID?
    var addressText = ""
    var isEditingAddress = false
    var searchEngine: SearchEngine = .stored() {
        didSet { searchEngine.store() }
    }

    var showingLibrary = false
    var showingSettings = false
    var blocksAds = UserDefaults.standard.bool(forKey: "IOS.BlocksAds") {
        didSet { UserDefaults.standard.set(blocksAds, forKey: "IOS.BlocksAds") }
    }
    var isFinding = false
    var findQuery = ""

    /// How a new page is made. The app installs `WKWebPage`; tests install a stand-in.
    @ObservationIgnored var makePage: () -> any WebPage = { WKWebPage() }

    var selected: Tab? {
        tabs.first { $0.id == selectedID }
    }

    init(startURL: URL? = nil) {
        let tab = Tab(page: makePage())
        tabs = [tab]
        selectedID = tab.id
        if let startURL { tab.load(startURL) }
    }

    // MARK: Tabs

    @discardableResult
    func newTab(url: URL? = nil, select shouldSelect: Bool = true) -> Tab {
        let tab = Tab(page: makePage())
        tabs.append(tab)
        if shouldSelect { select(tab) }
        if let url { tab.load(url) }
        return tab
    }

    func close(_ tab: Tab) {
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        tabs.remove(at: index)
        if tabs.isEmpty {
            let fresh = newTab(select: false)
            tabs = [fresh]
        }
        if selectedID == tab.id {
            let next = tabs[min(index, tabs.count - 1)]
            selectedID = next.id
            syncAddress()
        }
    }

    func select(_ tab: Tab) {
        selectedID = tab.id
        syncAddress()
    }

    func selectNext() {
        guard tabs.count > 1, let index = tabs.firstIndex(where: { $0.id == selectedID }) else { return }
        select(tabs[(index + 1) % tabs.count])
    }

    func selectPrevious() {
        guard tabs.count > 1, let index = tabs.firstIndex(where: { $0.id == selectedID }) else { return }
        select(tabs[(index - 1 + tabs.count) % tabs.count])
    }

    /// The address bar follows the page, unless it's being typed into.
    func syncAddress() {
        guard !isEditingAddress, let tab = selected else { return }
        addressText = tab.url?.absoluteString ?? ""
    }

    // MARK: Loading

    /// What Return in the bar does: an address loads, anything else searches.
    func submitAddress() {
        guard let tab = selected else { return }
        switch AddressEntry.parse(addressText, engine: searchEngine) {
        case .url(let url):
            tab.load(url)
        case .search(let query):
            if let url = searchEngine.searchURL(for: query) { tab.load(url) }
        case .empty:
            return
        }
        isEditingAddress = false
        syncAddress()
    }

    func openInNewTab(_ input: String) {
        switch AddressEntry.parse(input, engine: searchEngine) {
        case .url(let url): newTab(url: url)
        case .search(let query):
            if let url = searchEngine.searchURL(for: query) { newTab(url: url) }
        case .empty: break
        }
    }

    func home() {
        selected?.load(URL(string: "https://duckduckgo.com")!)
    }

    // MARK: Find

    func updateFind() {
        guard let tab = selected else { return }
        if findQuery.isEmpty { return }
        _ = tab.page.find(findQuery, forward: true)
    }
}
