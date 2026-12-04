import SwiftUI

/// What the shell needs to know about a placement that is not the user's choice itself.
///
/// `BarPlacement` is declared once, in `ChromeLayoutSettings.swift`; this file only adds the shell-side reading of it
/// — which edge the bar occupies, and which way a page's content should grow from it — so `RootView` and
/// `BrowserBar` stay free of switches over the enum.
extension BarPlacement {
    /// The edge the bar is pinned to. `safeAreaInset(edge:)` and the bar's own border both use it.
    var edge: VerticalEdge {
        switch self {
        case .top: .top
        case .bottom: .bottom
        }
    }

    /// The edge the bar sits towards, for a view that wants to know without asking the placement again.
    var isBottom: Bool { self == .bottom }

    /// The system image a settings row shows next to the choice, so the picker reads at a glance.
    var symbol: String {
        switch self {
        case .top: "rectangle.topthird.inset.filled"
        case .bottom: "rectangle.bottomthird.inset.filled"
        }
    }
}

extension SidebarStyle {
    /// The system image for the style row in Settings.
    var symbol: String {
        switch self {
        case .full: "sidebar.left"
        case .compact: "rectangle.leftthird.inset.filled"
        }
    }
}

extension SidebarOrder {
    /// The system image for the order row in Settings.
    var symbol: String {
        switch self {
        case .topDown: "arrow.down.to.line"
        case .bottomUp: "arrow.up.to.line"
        }
    }
}
