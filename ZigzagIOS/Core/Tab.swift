import Foundation
import Observation
import UIKit

/// One tab: the page behind it and what the chrome shows about it. The Mac app's `Tab` also owns history, favicons,
/// mute state, per-site settings and a thumbnail; the iOS shell starts with the parts a browser needs to be usable
/// and grows from there.
@MainActor
@Observable
final class Tab: Identifiable {
    let id = UUID()

    var title: String = "New Tab"
    var url: URL?
    var isLoading = false
    var progress: Double = 0
    var canGoBack = false
    var canGoForward = false
    var errorText: String?
    var favicon: UIImage?
    var isMuted = false

    @ObservationIgnored let page: any WebPage

    init(page: any WebPage, url: URL? = nil) {
        self.page = page
        page.onStateChange = { [weak self] in self?.read() }
        if let url { load(url) }
        read()
    }

    var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        return url?.host() ?? "New Tab"
    }

    var displayHost: String {
        guard let url else { return "" }
        return url.host()?.withoutWWW ?? url.absoluteString
    }

    var isSecure: Bool { url?.scheme?.lowercased() == "https" }

    func load(_ url: URL) {
        self.url = url
        page.load(url)
        read()
    }

    func goBack() { page.goBack() }
    func goForward() { page.goForward() }
    func reload() { page.reload() }
    func stop() { page.stop() }

    /// The page's own state, pulled into the tab's observable properties.
    func read() {
        url = page.url ?? url
        title = page.title ?? title
        isLoading = page.isLoading
        progress = page.estimatedProgress
        canGoBack = page.canGoBack
        canGoForward = page.canGoForward
        errorText = page.errorText
    }
}

extension String {
    /// `www.` is noise in an address bar, as the Mac app treats it.
    var withoutWWW: String {
        hasPrefix("www.") ? String(dropFirst(4)) : self
    }
}
