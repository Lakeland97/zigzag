import Foundation
import Testing
@testable import ZigzagIOS

/// Search: the URL each engine builds from what was typed, and the engine the shell remembers.
@MainActor
struct SearchEngineTests {
    private static let query = "swift concurrency & café ☕️"

    @Test(arguments: SearchEngine.allCases)
    func everyEngineRoundTripsTheQuery(_ engine: SearchEngine) throws {
        let url = try #require(engine.searchURL(for: Self.query))

        #expect(url.scheme == "https")
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let item = try #require(components.queryItems?.first { $0.name == "q" })
        #expect(item.value == Self.query, "\(engine.name) must give the query back unchanged")
    }

    @Test func eachEngineHasItsOwnAddress() {
        #expect(SearchEngine.duckDuckGo.searchURL(for: "x")?.host() == "duckduckgo.com")
        #expect(SearchEngine.duckDuckGo.searchURL(for: "x")?.path() == "")

        #expect(SearchEngine.google.searchURL(for: "x")?.host() == "www.google.com")
        #expect(SearchEngine.google.searchURL(for: "x")?.path() == "/search")

        #expect(SearchEngine.bing.searchURL(for: "x")?.host() == "www.bing.com")
        #expect(SearchEngine.bing.searchURL(for: "x")?.path() == "/search")

        #expect(SearchEngine.kagi.searchURL(for: "x")?.host() == "kagi.com")
        #expect(SearchEngine.kagi.searchURL(for: "x")?.path() == "/search")
    }

    @Test func storedDefaultsToDuckDuckGo() {
        let defaults = UserDefaults.standard
        let key = "IOS.SearchEngine"
        let previous = defaults.string(forKey: key)
        defer {
            if let previous {
                defaults.set(previous, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }

        defaults.removeObject(forKey: key)
        #expect(SearchEngine.stored() == .duckDuckGo)

        defaults.set("altavista", forKey: key)
        #expect(SearchEngine.stored() == .duckDuckGo, "an engine the shell doesn't know falls back")

        SearchEngine.kagi.store()
        #expect(SearchEngine.stored() == .kagi)
    }
}
