import Foundation
import SwiftUI
import UIKit

/// Handoff for the page in the selected tab.
///
/// iOS advertises the page as an `NSUserActivityTypeBrowsingWeb` activity carrying its URL; macOS then offers it in
/// whichever app handles that activity (Safari, or another browser that adopts it). The Mac's floating "hand this
/// page to my phone" button is not needed: Handoff is the system's own continuation channel.
///
/// The Mac app needs the same activity type for the round trip. It already knows the page URL; what it needs is
/// `NSUserActivityTypeBrowsingWeb` in `NSUserActivityTypes`, an activity created when a tab is selected, and a
/// receive path equivalent to `continueUserActivity(_:)` below. On this side the receiving app must also declare the
/// activity type in its Info.plist; that one-line shell change is deliberately left out of this additive slice, so
/// the modifier at the bottom is ready to attach but not attached.
@MainActor
final class ContinuityHandoff {
    /// The one type both sides must agree on.
    static let activityType = NSUserActivityTypeBrowsingWeb

    private(set) var currentActivity: NSUserActivity?

    /// Only a page a browser can show is worth handing off; `about:blank` and internal schemes are not.
    static func isWebURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }

    /// A fresh activity for one page. Separate from `update(for:)` so it can be used by tests and by the shell when a
    /// tab is created rather than selected.
    static func makeActivity(for url: URL, title: String?) -> NSUserActivity? {
        guard isWebURL(url) else { return nil }

        let activity = NSUserActivity(activityType: activityType)
        activity.webpageURL = url
        if let title, !title.isEmpty { activity.title = title }
        activity.isEligibleForHandoff = true
        // Browsing history does not belong in Spotlight or public indexing just because it is handed off.
        activity.isEligibleForSearch = false
        activity.isEligibleForPublicIndexing = false
        return activity
    }

    /// Call when the selected tab or its URL changes. Passing nil (or a non-web page) ends the current activity.
    func update(for tab: Tab?) {
        guard let tab, let url = tab.url, Self.isWebURL(url) else {
            end()
            return
        }

        if let activity = currentActivity, activity.webpageURL == url {
            // Same page, possibly a later title from the page. Keep one current activity rather than churning it.
            activity.title = tab.displayTitle
            activity.needsSave = true
            return
        }

        end()
        guard let activity = Self.makeActivity(for: url, title: tab.displayTitle) else { return }
        activity.becomeCurrent()
        currentActivity = activity
    }

    /// Stop advertising the page, as leaving a tab or closing the app should.
    func end() {
        currentActivity?.invalidate()
        currentActivity = nil
    }
}

extension BrowserModel {
    /// The receive side: a browsing activity from the Mac opens in a new tab. Returns whether it did.
    ///
    /// The URL is checked again because an activity's `webpageURL` is external input as far as this app is concerned.
    @discardableResult
    func continueUserActivity(_ activity: NSUserActivity) -> Bool {
        guard activity.activityType == ContinuityHandoff.activityType,
              let url = activity.webpageURL,
              ContinuityHandoff.isWebURL(url) else { return false }
        newTab(url: url)
        return true
    }
}

@MainActor
extension View {
    /// The `onContinueUserActivity` half of the round trip, ready for the shell's root view:
    ///
    ///     RootView().continueZigzagActivity(into: model)
    ///
    /// It is not attached in this slice because `RootView` and the app entry point belong to the shell. Also add
    /// `NSUserActivityTypeBrowsingWeb` to `NSUserActivityTypes` in the app's Info.plist or the call never arrives.
    func continueZigzagActivity(into model: BrowserModel) -> some View {
        onContinueUserActivity(ContinuityHandoff.activityType) { activity in
            // SwiftUI calls continue-activity handlers on the main thread; this states that to the compiler without
            // hopping to a later run loop and losing the launch-time delivery.
            MainActor.assumeIsolated {
                _ = model.continueUserActivity(activity)
            }
        }
    }
}
