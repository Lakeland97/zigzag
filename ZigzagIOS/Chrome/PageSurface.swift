import SwiftUI
import UIKit
import WebKit

/// A page's `UIView`, placed in SwiftUI, with an edge swipe for history that leaves vertical scrolling alone.
///
/// `WKWebView` already knows how to swipe its own history, but its gesture can fire from anywhere and competes with
/// the page. This puts a screen-edge recognizer on the page and turns the web view's own swipe off, so only a pull
/// from the very edge goes back or forward; a drag up or down still scrolls the page.
struct PageSurface: UIViewRepresentable {
    let tab: Tab

    func makeCoordinator() -> Coordinator {
        Coordinator(tab: tab)
    }

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.backgroundColor = .systemBackground

        let pageView = tab.page.view
        pageView.removeFromSuperview()
        pageView.translatesAutoresizingMaskIntoConstraints = true
        pageView.frame = container.bounds
        pageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        container.addSubview(pageView)

        if let webView = pageView as? WKWebView {
            webView.allowsBackForwardNavigationGestures = false
        }

        let back = UIScreenEdgePanGestureRecognizer(target: context.coordinator,
                                                    action: #selector(Coordinator.handleEdgePan(_:)))
        back.edges = .left
        back.cancelsTouchesInView = false
        back.delegate = context.coordinator
        container.addGestureRecognizer(back)

        let forward = UIScreenEdgePanGestureRecognizer(target: context.coordinator,
                                                       action: #selector(Coordinator.handleEdgePan(_:)))
        forward.edges = .right
        forward.cancelsTouchesInView = false
        forward.delegate = context.coordinator
        container.addGestureRecognizer(forward)

        return container
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.tab = tab
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var tab: Tab

        init(tab: Tab) {
            self.tab = tab
        }

        /// Let the page's own scroll pan run at the same time: a vertical drag that happens to begin at an edge
        /// still scrolls, and only the final horizontal test decides history.
        nonisolated func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }

        @objc func handleEdgePan(_ gesture: UIScreenEdgePanGestureRecognizer) {
            guard gesture.state == .ended, let view = gesture.view else { return }

            let translation = gesture.translation(in: view)
            let flick = gesture.velocity(in: view).x * 0.15
            let travel = translation.x + flick

            // A mostly-vertical drag from the edge belongs to the page's scroll, not to history.
            guard abs(translation.x) > abs(translation.y), abs(travel) > 50 else { return }

            if gesture.edges.contains(.left), travel > 0 {
                tab.goBack()
            } else if gesture.edges.contains(.right), travel < 0 {
                tab.goForward()
            }
        }
    }
}

/// The sentence a failed load gets. WebKit's own words are accurate but technical; the common failures get the
/// same plain language the Mac's error page uses.
enum PageErrorCopy {
    static func message(for error: String) -> String {
        let lower = error.lowercased()
        if lower.contains("offline") || lower.contains("internet connection") {
            return "Check your Wi-Fi or network connection, then try again."
        }
        if lower.contains("timed out") {
            return "The site took too long to answer. Try again in a moment."
        }
        if lower.contains("could not be found") || lower.contains("cannot find") || lower.contains("not found") {
            return "The address may have a typo, or the site may be down. Check the address and try again."
        }
        return error
    }
}

/// A page that didn't open, said in Zigzag's voice with the two things a person can do about it.
struct PageErrorState: View {
    let message: String
    let canGoBack: Bool
    let onRetry: () -> Void
    let onBack: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            ChromeGlyphTile(symbol: "wifi.exclamationmark", size: 50)

            Text("Can’t open this page")
                .font(.title3.weight(.semibold))

            Text(PageErrorCopy.message(for: message))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            HStack(spacing: 12) {
                Button("Try Again", action: onRetry)
                    .buttonStyle(.borderedProminent)
                if canGoBack {
                    Button("Back", action: onBack)
                        .buttonStyle(.bordered)
                }
            }
            .padding(.top, 2)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ZigzagChrome.pageGround)
    }
}

/// No tabs at all. `BrowserModel` keeps one alive, but a shell should still know what to say if it doesn't.
struct NoTabsState: View {
    let onNewTab: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            ChromeGlyphTile(symbol: "rectangle.on.rectangle", size: 50)

            Text("No tabs open")
                .font(.title3.weight(.semibold))

            Text("Open a tab to start browsing.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Button("New Tab", action: onNewTab)
                .buttonStyle(.borderedProminent)
                .padding(.top, 2)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ZigzagChrome.pageGround)
    }
}
