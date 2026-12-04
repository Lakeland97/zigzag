import UIKit
@testable import ZigzagIOS

/// A page that never touches WebKit: it records what the shell asks it to do and lets a test decide what state to
/// report back.
///
/// The real page is `WKWebPage`. Model tests are about tabs, the address bar and downloads, so they stand this in and
/// drive `onStateChange` by hand — no network, no navigation, no waiting.
@MainActor
final class FakeWebPage: WebPage {
    var url: URL?
    var title: String?
    var isLoading = false
    var estimatedProgress: Double = 0
    var canGoBack = false
    var canGoForward = false
    var errorText: String?

    let view = UIView()

    var onStateChange: (() -> Void)?

    private(set) var loads: [URL] = []
    private(set) var goBackCount = 0
    private(set) var goForwardCount = 0
    private(set) var reloadCount = 0
    private(set) var stopCount = 0
    private(set) var finds: [(text: String, forward: Bool)] = []
    private(set) var contentRules: [[String]] = []

    /// What the next `find` answers.
    var findResult = true

    func load(_ url: URL) {
        self.url = url
        loads.append(url)
    }

    func goBack() { goBackCount += 1 }
    func goForward() { goForwardCount += 1 }
    func reload() { reloadCount += 1 }
    func stop() { stopCount += 1 }

    @discardableResult
    func find(_ text: String, forward: Bool) -> Bool {
        finds.append((text: text, forward: forward))
        return findResult
    }

    func setContentRules(_ json: [String]) {
        contentRules.append(json)
    }

    /// Tell the tab that owns this page that its state changed, as the real page does from its KVO callbacks.
    ///
    /// Set any of the properties above first; this is the only thing a test needs to call to deliver the news.
    func fire() {
        onStateChange?()
    }
}
