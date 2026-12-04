import UIKit

/// One page in a tab, as the iOS shell sees it. The Mac app's `Tab` owns a `WKWebView` directly inside an AppKit
/// hierarchy; here the engine is behind a protocol so the shell, the tests and the platform stubs can each stand in
/// for it. `WKWebPage` is the real one.
@MainActor
protocol WebPage: AnyObject {
    var url: URL? { get }
    var title: String? { get }
    var isLoading: Bool { get }
    var estimatedProgress: Double { get }
    var canGoBack: Bool { get }
    var canGoForward: Bool { get }
    /// Why the last load failed, in a sentence, or nil.
    var errorText: String? { get }

    /// What the tab puts on screen.
    var view: UIView { get }

    /// Called whenever any of the properties above change.
    var onStateChange: (() -> Void)? { get set }

    func load(_ url: URL)
    func goBack()
    func goForward()
    func reload()
    func stop()
    @discardableResult func find(_ text: String, forward: Bool) -> Bool
    /// Compiles and applies content rules; empty rules clear them.
    func setContentRules(_ json: [String])
}
