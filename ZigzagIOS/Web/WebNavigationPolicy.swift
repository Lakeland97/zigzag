import Foundation

/// What a navigation action should do, independent of WebKit so it can be tested by itself.
enum WebNavigationDecision: Equatable {
    case allow
    case download
    case external(URL)
}

/// Where a URL belongs: in this page, in the Downloads list, or in another app.
enum WebNavigationPolicy {
    /// Schemes the web view is allowed to handle itself. Everything else is for another app, the same choice the
    /// Mac's handoff rules make by hand.
    static let inPageSchemes: Set<String> = ["http", "https", "about", "file", "data", "blob", "javascript"]

    static func decide(url: URL?, shouldDownload: Bool) -> WebNavigationDecision {
        if shouldDownload { return .download }
        guard let url, let scheme = url.scheme?.lowercased(), !scheme.isEmpty else { return .allow }
        return inPageSchemes.contains(scheme) ? .allow : .external(url)
    }
}
