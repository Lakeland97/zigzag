import UIKit
import WebKit

/// The real page: a `WKWebView` behind `WebPage`.
///
/// On the Mac this is `Tab`'s own web view inside `PageHolder`; iOS has no page holders or split views, so the shell
/// keeps one web view per tab and swaps them in and out of the hierarchy.
@MainActor
final class WKWebPage: NSObject, WebPage {
    let webView: WKWebView
    var view: UIView { webView }

    var onStateChange: (() -> Void)?

    private(set) var url: URL?
    private(set) var title: String?
    private(set) var isLoading = false
    private(set) var estimatedProgress: Double = 0
    private(set) var errorText: String?
    private(set) var canGoBack = false
    private(set) var canGoForward = false
    private var observations: [NSKeyValueObservation] = []

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.isElementFullscreenEnabled = true
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        observe()
    }

    private func observe() {
        observations = [
            webView.observe(\.url, options: [.new]) { [weak self] _, _ in self?.changed() },
            webView.observe(\.title, options: [.new]) { [weak self] _, _ in self?.changed() },
            webView.observe(\.isLoading, options: [.new]) { [weak self] _, _ in self?.changed() },
            webView.observe(\.estimatedProgress, options: [.new]) { [weak self] _, _ in self?.changed() },
            webView.observe(\.canGoBack, options: [.new]) { [weak self] _, _ in self?.changed() },
            webView.observe(\.canGoForward, options: [.new]) { [weak self] _, _ in self?.changed() },
        ]
    }

    private func changed() {
        url = webView.url
        title = webView.title
        isLoading = webView.isLoading
        estimatedProgress = webView.estimatedProgress
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
        onStateChange?()
    }

    func load(_ url: URL) {
        errorText = nil
        webView.load(URLRequest(url: url))
        changed()
    }

    func goBack() { webView.goBack() }
    func goForward() { webView.goForward() }
    func reload() { webView.reload() }
    func stop() { webView.stopLoading() }

    @discardableResult
    func find(_ text: String, forward: Bool) -> Bool {
        let configuration = WKFindConfiguration()
        configuration.backwards = !forward
        configuration.wraps = true
        configuration.caseSensitive = false
        webView.find(text, configuration: configuration) { _ in }
        return true
    }

    func setContentRules(_ json: [String]) {
        let store = WKContentRuleListStore.default()
        webView.configuration.userContentController.removeAllContentRuleLists()
        for (index, rules) in json.enumerated() {
            store?.compileContentRuleList(forIdentifier: "zigzag-ios-\(index)", encodedContentRuleList: rules) { [weak self] list, _ in
                guard let list, let self else { return }
                self.webView.configuration.userContentController.add(list)
            }
        }
    }
}

extension WKWebPage: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true
        errorText = nil
        changed()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        changed()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        failed(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        failed(error)
    }

    private func failed(_ error: Error) {
        let ns = error as NSError
        // A cancelled load is the person navigating away, not a failure to say.
        if ns.domain == NSURLErrorDomain, ns.code == NSURLErrorCancelled { return }
        isLoading = false
        errorText = error.localizedDescription
        changed()
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        // A link the page means as a download: let the download begin, and tell the shell.
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download)
            return
        }
        if let url = navigationAction.request.url, let scheme = url.scheme?.lowercased(),
           !["http", "https", "about", "file", "data", "blob"].contains(scheme) {
            // A custom scheme is for an app outside Zigzag: the same choice the Mac's handoff rules make, by hand.
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        decisionHandler(navigationResponse.canShowMIMEType ? .allow : .download)
    }
}

extension WKWebPage: WKUIDelegate {
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        // A target=_blank link: load it in this tab rather than dropping it, for now. The tab-strip work gives this
        // its own tab.
        if let url = navigationAction.request.url { load(url) }
        return nil
    }
}

extension WKWebPage: WKDownloadDelegate {
    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String) async -> URL? {
        DownloadsModel.shared.destination(suggestedFilename: suggestedFilename)
    }
}
