import UIKit
import WebKit

/// The real page: a `WKWebView` behind `WebPage`.
///
/// On the Mac this is `Tab`'s own web view inside `PageHolder`; iOS has no page holders or split views, so the shell
/// keeps one web view per tab and swaps them in and out of the hierarchy.
///
/// Everything the page owns is main actor state. KVO and WebKit completions are not always delivered on the main
/// thread, so they hop through `WebEngineThread` before touching it.
@MainActor
final class WKWebPage: NSObject, WebPage, WebPageControls {
    let webView: WKWebView
    var view: UIView { webView }

    var onStateChange: (() -> Void)?

    private(set) var url: URL?
    private(set) var title: String?
    private(set) var isLoading = false
    private(set) var estimatedProgress: Double = 0
    private(set) var canGoBack = false
    private(set) var canGoForward = false
    private(set) var failure: WebFailure?
    var errorText: String? { failure?.sentence }

    /// Private pages share nothing with the rest of the app: their own non-persistent WebKit data store.
    let isPrivate: Bool

    var pageZoom: Double {
        get { Double(webView.pageZoom) }
        set { apply(pageZoom: newValue, persist: true) }
    }

    private(set) var isContentBlockingEnabled = false
    private(set) var isReaderCleanupEnabled = false

    private let defaults: UserDefaults
    private var observations: [NSKeyValueObservation] = []
    /// The address the person asked for, until WebKit starts the navigation it actually makes.
    private var requestedURL: URL?

    private var contentRuleList: WKContentRuleList?
    private var contentRuleGeneration = 0
    private var rawRuleGeneration = 0
    private var rawRuleLists: [WKContentRuleList] = []

    /// Downloads this page started, keyed by the `WKDownload` object WebKit hands back.
    private var downloads: [ObjectIdentifier: DownloadsModel.PreparedDownload] = [:]
    private var downloadProgress: [ObjectIdentifier: NSKeyValueObservation] = [:]

    init(`private`: Bool = false, defaults: UserDefaults = .standard) {
        self.isPrivate = `private`
        self.defaults = defaults

        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.isElementFullscreenEnabled = true
        configuration.websiteDataStore = WebDataStoreChoice.forPrivate(`private`).makeStore()
        webView = WKWebView(frame: .zero, configuration: configuration)

        super.init()

        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true

        observe()
        apply(pageZoom: WebZoom.stored(in: defaults), persist: false)

        // The shell's existing settings toggle is the engine's default; the chrome may also call
        // `setContentBlocking(_:)` when it grows a live control.
        if defaults.bool(forKey: WebPreferenceKey.contentBlocking) {
            setContentBlocking(true)
        }
    }

    // MARK: State

    private func observe() {
        observations = [
            webView.observe(\.url, options: [.new]) { [weak self] _, _ in
                WebEngineThread.onMain { self?.changed() }
            },
            webView.observe(\.title, options: [.new]) { [weak self] _, _ in
                WebEngineThread.onMain { self?.changed() }
            },
            webView.observe(\.isLoading, options: [.new]) { [weak self] _, _ in
                WebEngineThread.onMain { self?.changed() }
            },
            webView.observe(\.estimatedProgress, options: [.new]) { [weak self] _, _ in
                WebEngineThread.onMain { self?.changed() }
            },
            webView.observe(\.canGoBack, options: [.new]) { [weak self] _, _ in
                WebEngineThread.onMain { self?.changed() }
            },
            webView.observe(\.canGoForward, options: [.new]) { [weak self] _, _ in
                WebEngineThread.onMain { self?.changed() }
            },
        ]
    }

    private func changed() {
        // Keep the requested address until WebKit starts the navigation it actually makes.
        url = requestedURL ?? webView.url ?? url
        title = webView.title
        isLoading = webView.isLoading
        estimatedProgress = webView.estimatedProgress
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
        onStateChange?()
    }

    // MARK: WebPage

    func load(_ url: URL) {
        failure = nil
        requestedURL = url
        self.url = url
        webView.load(URLRequest(url: url))
        changed()
    }

    func goBack() {
        requestedURL = nil
        webView.goBack()
    }

    func goForward() {
        requestedURL = nil
        webView.goForward()
    }

    func reload() {
        failure = nil
        requestedURL = nil
        webView.reload()
        changed()
    }

    func stop() {
        requestedURL = nil
        webView.stopLoading()
        isLoading = false
        changed()
    }

    @discardableResult
    func find(_ text: String, forward: Bool) -> Bool {
        let configuration = WKFindConfiguration()
        configuration.backwards = !forward
        configuration.wraps = true
        configuration.caseSensitive = false
        webView.find(text, configuration: configuration) { _ in }
        return true
    }

    // MARK: Content rules

    /// Raw rule JSON from the shell, kept for the protocol's sake. Compiled lists are replaced as a group.
    func setContentRules(_ json: [String]) {
        rawRuleGeneration += 1
        let generation = rawRuleGeneration
        for list in rawRuleLists {
            webView.configuration.userContentController.remove(list)
        }
        rawRuleLists = []

        guard !json.isEmpty else { return }

        let store = WKContentRuleListStore.default()
        for (index, rules) in json.enumerated() {
            store?.compileContentRuleList(forIdentifier: "zigzag-ios-\(generation)-\(index)",
                                          encodedContentRuleList: rules) { [weak self] list, _ in
                WebEngineThread.onMain {
                    guard let self, generation == self.rawRuleGeneration, let list else { return }
                    self.rawRuleLists.append(list)
                    self.webView.configuration.userContentController.add(list)
                }
            }
        }
    }

    func setContentBlocking(_ enabled: Bool) {
        guard enabled != isContentBlockingEnabled else { return }
        isContentBlockingEnabled = enabled
        contentRuleGeneration += 1

        guard enabled else {
            if let list = contentRuleList {
                webView.configuration.userContentController.remove(list)
                contentRuleList = nil
            }
            return
        }

        if let list = contentRuleList {
            webView.configuration.userContentController.add(list)
            return
        }

        // No bundled list means no blocking, and no error the person cannot act on.
        guard let rules = ContentBlockingRules.bundled() else { return }
        let generation = contentRuleGeneration
        WKContentRuleListStore.default()?.compileContentRuleList(forIdentifier: ContentBlockingRules.identifier,
                                                                  encodedContentRuleList: rules) { [weak self] list, _ in
            WebEngineThread.onMain {
                guard let self, let list,
                      self.isContentBlockingEnabled,
                      generation == self.contentRuleGeneration else { return }
                self.contentRuleList = list
                self.webView.configuration.userContentController.add(list)
            }
        }
    }

    // MARK: Reader clean-up

    func setReaderCleanup(_ enabled: Bool) {
        guard enabled != isReaderCleanupEnabled else { return }
        isReaderCleanupEnabled = enabled
        // This engine installs no other user scripts, so clearing them all is the safe way to remove the one script.
        webView.configuration.userContentController.removeAllUserScripts()
        if enabled {
            let script = WKUserScript(source: ReaderCleanup.source,
                                      injectionTime: .atDocumentStart,
                                      forMainFrameOnly: false)
            webView.configuration.userContentController.addUserScript(script)
        }
    }

    // MARK: Zoom

    private func apply(pageZoom: Double, persist: Bool) {
        let value = WebZoom.clamp(pageZoom)
        webView.pageZoom = CGFloat(value)
        if persist { WebZoom.store(value, in: defaults) }
    }
}

// MARK: - Navigation

extension WKWebPage: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        requestedURL = nil
        isLoading = true
        failure = nil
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

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        isLoading = false
        failure = .pageCrashed
        changed()
    }

    private func failed(_ error: Error) {
        // A cancelled load is the person navigating away, not a failure to say.
        guard let failure = WebFailure(error: error) else { return }
        isLoading = false
        self.failure = failure
        changed()
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        switch WebNavigationPolicy.decide(url: navigationAction.request.url,
                                          shouldDownload: navigationAction.shouldPerformDownload) {
        case .allow:
            decisionHandler(.allow)
        case .download:
            decisionHandler(.download)
        case .external(let url):
            decisionHandler(.cancel)
            openExternally(url)
        }
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        decisionHandler(navigationResponse.canShowMIMEType ? .allow : .download)
    }

    /// A `mailto:`, `tel:`, `itms-apps:` or another app's link. The system is asked once; if it refuses, the page
    /// says so instead of dropping the tap.
    private func openExternally(_ url: URL) {
        UIApplication.shared.open(url, options: [:]) { [weak self] opened in
            guard !opened else { return }
            WebEngineThread.onMain {
                guard let self else { return }
                self.failure = .externalScheme(url.scheme ?? "")
                self.changed()
            }
        }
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

// MARK: - Downloads

extension WKWebPage: WKDownloadDelegate {
    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        track(download)
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        track(download)
    }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String) async -> URL? {
        let prepared = DownloadsModel.shared.prepareDownload(response: response,
                                                             suggestedFilename: suggestedFilename)
        track(download, item: prepared)
        return prepared.destination
    }

    func downloadDidFinish(_ download: WKDownload) {
        let key = ObjectIdentifier(download)
        downloadProgress.removeValue(forKey: key)?.invalidate()
        guard let item = downloads.removeValue(forKey: key) else { return }
        DownloadsModel.shared.finish(item.id, at: item.destination)
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        let key = ObjectIdentifier(download)
        downloadProgress.removeValue(forKey: key)?.invalidate()
        guard let item = downloads.removeValue(forKey: key) else { return }

        // A partial file is not a download; leave nothing behind in either outcome.
        try? FileManager.default.removeItem(at: item.destination)
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain, ns.code == NSURLErrorCancelled {
            DownloadsModel.shared.cancel(item.id)
        } else {
            DownloadsModel.shared.fail(item.id, reason: WebFailure.sentence(for: error))
        }
    }

    private func track(_ download: WKDownload, item: DownloadsModel.PreparedDownload? = nil) {
        download.delegate = self
        let key = ObjectIdentifier(download)
        if let item { downloads[key] = item }
        guard downloadProgress[key] == nil else { return }

        downloadProgress[key] = download.progress.observe(\.fractionCompleted, options: [.new]) { [weak self] progress, _ in
            let fraction = progress.fractionCompleted
            WebEngineThread.onMain {
                self?.updateDownload(key, fraction: fraction)
            }
        }
    }

    private func updateDownload(_ key: ObjectIdentifier, fraction: Double) {
        guard let item = downloads[key] else { return }
        DownloadsModel.shared.update(item.id, progress: min(max(fraction, 0), 1))
    }
}
