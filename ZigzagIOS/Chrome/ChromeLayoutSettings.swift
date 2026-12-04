import SwiftUI

/// Where the address bar sits: the top, as a desktop browser has it, or the bottom, where a thumb reaches on a phone.
enum BarPlacement: String, CaseIterable, Identifiable {
    case top
    case bottom

    var id: String { rawValue }
    var title: String { self == .top ? "Top" : "Bottom" }

    static var stored: BarPlacement {
        get { UserDefaults.standard.string(forKey: "IOS.BarPlacement").flatMap(BarPlacement.init(rawValue:)) ?? .top }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "IOS.BarPlacement") }
    }
}

/// Which end the sidebar's list starts from. `bottomUp` is the same layout read the other way, so the items nearest a
/// thumb are the ones nearest the bar.
enum SidebarOrder: String, CaseIterable, Identifiable {
    case topDown
    case bottomUp

    var id: String { rawValue }
    var title: String { self == .topDown ? "Top to Bottom" : "Bottom to Top" }

    static var stored: SidebarOrder {
        get { UserDefaults.standard.string(forKey: "IOS.SidebarOrder").flatMap(SidebarOrder.init(rawValue:)) ?? .topDown }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "IOS.SidebarOrder") }
    }
}

/// How much of the sidebar shows: the full column, or a rail of icons that opens into a pill.
enum SidebarStyle: String, CaseIterable, Identifiable {
    case full
    case compact

    var id: String { rawValue }
    var title: String { self == .full ? "Full" : "Compact" }

    static var stored: SidebarStyle {
        get { UserDefaults.standard.string(forKey: "IOS.SidebarStyle").flatMap(SidebarStyle.init(rawValue:)) ?? .full }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "IOS.SidebarStyle") }
    }
}

/// Which edge the sidebar sits on. Controls inside it belong on the outside edge — the one away from the page — so a
/// control means the same thing relative to the screen whichever side the sidebar is on.
enum SidebarEdge: String, CaseIterable, Identifiable {
    case leading
    case trailing

    var id: String { rawValue }
    var title: String { self == .leading ? "Left" : "Right" }

    static var stored: SidebarEdge {
        get { UserDefaults.standard.string(forKey: "IOS.SidebarEdge").flatMap(SidebarEdge.init(rawValue:)) ?? .leading }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "IOS.SidebarEdge") }
    }

    /// The side nearest the screen edge, where controls sit and where a pill opens from.
    var outer: SidebarEdge { self }
    /// The side nearest the page: the side a pill grows toward and a title reads toward.
    var inner: SidebarEdge { self == .leading ? .trailing : .leading }
    /// Whether the page is to the left of this sidebar. A pill always opens that way.
    var pageIsLeft: Bool { self == .trailing }
    /// The horizontal alignment a pill's contents are pinned to: the control cluster's side.
    var outerAlignment: HorizontalAlignment { self == .leading ? .leading : .trailing }
    /// The outer top corner, where a per-item badge sits so it stays by the same screen edge.
    var outerTopCorner: Alignment { self == .leading ? .topLeading : .topTrailing }
    /// The outer bottom corner, for a status dot that belongs to the same edge.
    var outerBottomCorner: Alignment { self == .leading ? .bottomLeading : .bottomTrailing }
    /// Nudges a corner badge into the tile, away from the screen edge.
    var outwardBadgeNudge: CGFloat { self == .leading ? 2 : -2 }
    /// A count badge's horizontal offset from a tile's centre, toward the tile's outer corner.
    var outerBadgeOffset: CGFloat { self == .leading ? -12 : 12 }
}

extension EnvironmentValues {
    /// The sidebar's order, so the sidebar and the shell agree without either owning the other's state.
    @Entry var sidebarOrder: SidebarOrder = .topDown
    /// The sidebar's width style.
    @Entry var sidebarStyle: SidebarStyle = .full
    /// The edge the sidebar sits on; controls inside it go on the outside edge.
    @Entry var sidebarEdge: SidebarEdge = .leading
}
