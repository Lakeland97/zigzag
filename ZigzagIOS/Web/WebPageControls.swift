import Foundation

/// The optional controls `WKWebPage` offers beyond the `WebPage` protocol the shell already knows. The chrome can
/// cast its page to this when it grows the matching buttons; keeping it separate means `Core/WebPage.swift` does not
/// change and a stand-in page in tests is not forced to implement any of it.
@MainActor
protocol WebPageControls: AnyObject {
    /// Private pages use a non-persistent WebKit data store.
    var isPrivate: Bool { get }
    /// 0.5–2.0, persisted in `UserDefaults`.
    var pageZoom: Double { get set }
    /// Compiles and applies the bundled ad/tracker rules, or removes them.
    func setContentBlocking(_ enabled: Bool)
    /// Hides sticky headers and oversized overlays at document start.
    func setReaderCleanup(_ enabled: Bool)
}
