import Foundation

/// A search or address typed into the bar, turned into something to load. The Mac app's rules live in
/// `CommandBar`/`SiteSearch`; this is the part that is the same on every platform.
enum SearchEngine: String, CaseIterable, Identifiable {
    case duckDuckGo
    case google
    case bing
    case kagi

    var id: String { rawValue }

    var name: String {
        switch self {
        case .duckDuckGo: "DuckDuckGo"
        case .google: "Google"
        case .bing: "Bing"
        case .kagi: "Kagi"
        }
    }

    func searchURL(for query: String) -> URL? {
        var components = URLComponents()
        components.scheme = "https"
        switch self {
        case .duckDuckGo:
            components.host = "duckduckgo.com"
            components.queryItems = [URLQueryItem(name: "q", value: query)]
        case .google:
            components.host = "www.google.com"
            components.path = "/search"
            components.queryItems = [URLQueryItem(name: "q", value: query)]
        case .bing:
            components.host = "www.bing.com"
            components.path = "/search"
            components.queryItems = [URLQueryItem(name: "q", value: query)]
        case .kagi:
            components.host = "kagi.com"
            components.path = "/search"
            components.queryItems = [URLQueryItem(name: "q", value: query)]
        }
        return components.url
    }

    static func stored() -> SearchEngine {
        UserDefaults.standard.string(forKey: "IOS.SearchEngine").flatMap(SearchEngine.init(rawValue:)) ?? .duckDuckGo
    }

    func store() { UserDefaults.standard.set(rawValue, forKey: "IOS.SearchEngine") }
}

/// What to do with what was typed. A scheme means a real address; a bare word or phrase means a search; a host-like
/// word with a dot means an address that is missing its scheme.
enum AddressEntry: Equatable {
    case url(URL)
    case search(String)
    case empty

    static func parse(_ text: String, engine: SearchEngine = .duckDuckGo) -> AddressEntry {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }

        let knownSchemes: Set<String> = ["http", "https", "file", "data", "about", "ftp", "mailto", "tel"]
        if let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(), knownSchemes.contains(scheme) {
            return .url(url)
        }

        // A host with a dot and no spaces is an address; anything else is a search.
        let looksLikeHost = !trimmed.contains(" ") && trimmed.contains(".") && !trimmed.hasPrefix(".")
        if looksLikeHost, let url = URL(string: "https://\(trimmed)") {
            return .url(url)
        }
        if let url = engine.searchURL(for: trimmed) { return .url(url) }
        return .search(trimmed)
    }
}
