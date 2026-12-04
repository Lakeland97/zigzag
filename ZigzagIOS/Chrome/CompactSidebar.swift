import SwiftUI
import UIKit

// MARK: - The rules, without a view

/// What the compact rail draws, listed from top to bottom.
enum CompactRailEntry: Hashable {
    case space
    case tab(Tab.ID)
    case action(CompactRailAction)
}

/// The two pinned actions at the end of the rail.
enum CompactRailAction: Hashable {
    case downloads
    case newTab

    var title: String {
        switch self {
        case .downloads: "Downloads"
        case .newTab: "New Tab"
        }
    }

    var symbol: String {
        switch self {
        case .downloads: "arrow.down.circle"
        case .newTab: "plus"
        }
    }
}

/// A block of the rail, named the way a reader sees it from top to bottom.
enum CompactRailSection: Hashable {
    case space
    case tabs
    case pinned
}

/// Which edge of the window the sidebar sits on.
///
/// The sidebar's controls belong to its **outside** — the side away from the page — so a control means the same thing
/// in the same place relative to the screen edge whichever side the sidebar is on. `.leading` means the left edge and
/// `.trailing` the right one.
enum SidebarEdge: String, Hashable {
    case leading
    case trailing

    /// The side nearest the screen edge, where the controls sit and where a pill opens from.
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

/// A slot in a mirrored row, named from the sidebar's outside edge inward.
enum CompactRowSlot: Hashable {
    /// Nearest the screen edge: the control cluster or the space's dot.
    case outer
    /// The marker or glyph in the middle.
    case middle
    /// Nearest the page: the title or the count that follows it.
    case inner
}

/// A control in a tab's pill. Listed here once so both edges render the same glyphs in the same outer-to-inner order.
enum CompactPillControl: String, CaseIterable, Hashable {
    case mute
    case close

    /// The SF Symbol, or the symbol for each state. Mirroring moves a control; it never renames or rotates it.
    func symbol(isMuted: Bool) -> String {
        switch self {
        case .mute: isMuted ? "speaker.slash.fill" : "speaker.wave.2"
        case .close: "xmark"
        }
    }

    func label(isMuted: Bool) -> String {
        switch self {
        case .mute: isMuted ? "Unmute" : "Mute"
        case .close: "Close Tab"
        }
    }
}

/// Where the compact rail puts things, given the edge it is on. No view, so the mirroring can be tested.
///
/// Only positions change with the edge. The glyphs, the order of controls from the outer edge inward, and the text's
/// own reading direction are the same on both sides: nothing here is flipped with `scaleEffect` or by reversing text.
struct CompactSidebarGeometry: Equatable {
    var edge: SidebarEdge

    init(edge: SidebarEdge) {
        self.edge = edge
    }

    /// Where a pill's controls sit: its outside edge, nearest the screen edge.
    var controlSide: SidebarEdge { edge.outer }

    /// The title's growth side: the page side of the pill. A trailing sidebar's title grows to the left.
    var titleGrowth: SidebarEdge { edge.inner }

    /// The title's text alignment: it hugs the monogram and controls, then runs toward the page.
    var titleAlignment: HorizontalAlignment { controlSide.outerAlignment }

    /// Which side of the rail's column the pinned downloads and + stack against: the outside edge.
    var pinnedStackSide: SidebarEdge { edge.outer }

    /// Which side the space selector's disclosure chevron sits on: the outside edge.
    var chevronSide: SidebarEdge { edge.outer }

    /// The controls from the outer edge inward. The same order on both edges, so the control nearest the outer
    /// corner — close — stays nearest that corner when the sidebar moves.
    var controlOrder: [CompactPillControl] { [.close, .mute] }

    /// The controls left to right as they are drawn on this edge. Mirroring reorders where each one sits without
    /// changing which controls there are or what each one looks like.
    var renderedControls: [CompactPillControl] {
        controlSide == .leading ? controlOrder : Array(controlOrder.reversed())
    }

    /// The glyphs a pill's controls draw, left to right, for the same state. Equal on both edges.
    func controlGlyphs(isMuted: Bool) -> [String] {
        renderedControls.map { $0.symbol(isMuted: isMuted) }
    }

    /// Whether the page sits to the left of the pill: true for a trailing sidebar.
    var opensLeftward: Bool { edge.pageIsLeft }

    /// Where a pill's outer-corner-anchored container starts: the rail's page-side edge, before the gap.
    func pillContainerOffset(railWidth: CGFloat) -> CGFloat {
        edge == .leading ? railWidth : -railWidth
    }

    /// The pill's offset from the rail's outer edge, positive to the right.
    ///
    /// A leading rail's pill starts one rail-width plus the gap to its right, over the page; a trailing rail's is the
    /// mirror image to the left. The row anchors it on the outer edge and applies this, so the pill opens inward —
    /// never off the screen edge, where it would be clipped.
    func pillOffset(railWidth: CGFloat, gap: CGFloat) -> CGFloat {
        pillContainerOffset(railWidth: railWidth) + (edge == .leading ? gap : -gap)
    }

    /// The pill's span from the rail's page-side edge, positive over the page: the check that it opens inward.
    ///
    /// Measured from that edge alone, a leading pill occupies `gap…gap+width` and a trailing one the mirror image
    /// `-(gap+width)…-gap`, so every point of it lies on the page side of the rail on both edges.
    func pillSpan(gap: CGFloat, width: CGFloat) -> ClosedRange<CGFloat> {
        let near = pillOffset(railWidth: 0, gap: gap)
        let far = edge == .leading ? near + width : near - width
        return edge == .leading ? near...far : far...near
    }

    /// Where each slot of a mirrored row lands, left to right, named from the sidebar's outside inward.
    ///
    /// `.leading` reads `outer, middle, inner`; `.trailing` reads `inner, middle, outer`. The mirrored row draws in
    /// exactly this order, so the tests can pin the positions without a render.
    var rowSlots: [CompactRowSlot] {
        edge == .leading ? [.outer, .middle, .inner] : [.inner, .middle, .outer]
    }

    /// Every symbol the rail draws. The list does not depend on the edge: only where each one sits does.
    static let glyphs: [String] = [
        "chevron.up.chevron.down",
        "speaker.wave.2",
        "speaker.slash.fill",
        "xmark",
        "arrow.down.circle",
        "plus",
    ]

    /// The glyphs this rail draws, for the guard that mirroring moves them without renaming or flipping them.
    var glyphs: [String] { Self.glyphs }
}

/// The rail's order, and nothing about its look.
///
/// One list is built the way the Mac builds its sidebar — the space selector, the tabs, then the pinned actions — and
/// `bottomUp` reverses that one container. There is no second arrangement to keep in step.
struct CompactRailLayout: Equatable {
    var order: SidebarOrder

    init(order: SidebarOrder) {
        self.order = order
    }

    /// The entries from top to bottom. `tabIDs` are the model's tabs in their own order.
    func entries(tabIDs: [Tab.ID]) -> [CompactRailEntry] {
        let topDown: [CompactRailEntry] = [.space]
            + tabIDs.map { .tab($0) }
            + [.action(.downloads), .action(.newTab)]
        return order == .topDown ? topDown : Array(topDown.reversed())
    }

    /// The pinned actions from top to bottom: downloads above +, read the other way at the bottom.
    var pinnedActions: [CompactRailAction] {
        order == .topDown ? [.downloads, .newTab] : [.newTab, .downloads]
    }

    /// The named blocks from top to bottom, so the inversion is visible at a glance.
    var sections: [CompactRailSection] {
        order == .topDown ? [.space, .tabs, .pinned] : [.tabs, .pinned, .space]
    }
}

/// What a tab's pill shows, worked out without a view so the behaviour can be tested.
@MainActor
struct CompactTabPill: Equatable {
    let title: String
    let host: String
    let monogram: String
    let isMuted: Bool
    let showsClose: Bool

    init(tab: Tab) {
        let title = tab.displayTitle
        let host = tab.displayHost
        self.title = title
        self.host = host
        self.monogram = Self.monogram(title: title, host: host)
        self.isMuted = tab.isMuted
        self.showsClose = true
    }

    /// A favicon's stand-in on the rail: the host's first letter, or the title's when there is no host yet.
    static func monogram(title: String, host: String) -> String {
        let source = host.isEmpty ? title : host
        guard let first = source.first(where: { $0.isLetter || $0.isNumber }) else { return "•" }
        return String(first).uppercased()
    }
}

/// The downloads pill's label and count: the rail shows the count beside the arrow, the pill repeats it in words.
struct CompactDownloadsPill: Equatable {
    let count: Int

    var title: String { "Downloads" }
    var countText: String? { count > 0 ? String(count) : nil }

    var accessibilityLabel: String {
        count == 1 ? "Downloads, 1 item" : "Downloads, \(count) items"
    }
}

/// How wide the space pill is: the longest name plus the dot, checkmark and padding around it.
///
/// The pill sizes to what it holds, never to the column the rail sits in — but it stops at a maximum so a very long
/// space name truncates instead of covering the page.
enum CompactSpacePillWidth {
    static let minimum: CGFloat = 132
    static let maximum: CGFloat = 184
    /// The dot, the gaps and the checkmark beside a name.
    static let chrome: CGFloat = 58

    static func width(names: [String], measure: (String) -> CGFloat) -> CGFloat {
        let widest = names.map(measure).max() ?? 0
        return min(max(minimum, widest + chrome), maximum)
    }
}

/// One space the rail can switch to. The PoC has no spaces store yet, so the host supplies the list; this is the
/// smallest shape a real one needs: an identity, a name, and the colour its dot and tile tints use.
struct CompactSpace: Identifiable, Hashable {
    let id: UUID
    var name: String
    var color: Color

    init(id: UUID = UUID(), name: String, color: Color) {
        self.id = id
        self.name = name
        self.color = color
    }
}

extension CompactSpace {
    /// Stand-in spaces until the shell owns a spaces store. The view takes any list, so replacing these with the
    /// library's spaces needs no change here; nothing below is persisted or promised to survive a merge.
    static let placeholder: [CompactSpace] = [
        CompactSpace(name: "Personal", color: Color(red: 0.30, green: 0.55, blue: 0.80)),
        CompactSpace(name: "Work", color: Color(red: 0.34, green: 0.62, blue: 0.43)),
        CompactSpace(name: "Reading", color: Color(red: 0.83, green: 0.46, blue: 0.36)),
    ]
}

// MARK: - The rail

/// The compact iPad sidebar: a rail of tab icons that opens into a pill under the pointer, or under a finger.
///
/// The rail keeps the full sidebar's footprint — it fills the column the split view already gives the sidebar and
/// draws its icons along the outside edge of that column. A pill opens inward into the column's free width, so
/// switching styles never reflows the page and nothing is drawn off the screen edge to be clipped.
struct CompactSidebarView: View {
    @Bindable var model: BrowserModel
    @Binding var destination: PadDestination
    /// Which screen edge the sidebar is against. The shell passes `.leading` today; see `PadSidebarView`.
    var edge: SidebarEdge = .leading
    /// The spaces the selector offers. The shell has no spaces store yet; when it does, pass its list here and the
    /// rail needs no other change.
    var spaces: [CompactSpace] = CompactSpace.placeholder

    @Environment(\.sidebarOrder) private var order
    @State private var downloads = DownloadsModel.shared
    /// Which space is showing. A placeholder selection until a real spaces store is handed in.
    @State private var selectedSpaceID: CompactSpace.ID?
    /// Which row has its pill out. Tap-pinned pills survive the pointer leaving; hover ones do not.
    @State private var openEntry: CompactRailEntry?
    @State private var pinnedByTap = false

    private let railWidth: CGFloat = 56
    private let tileWidth: CGFloat = 40
    private let pillGap: CGFloat = 6
    /// How many spaces the selector shows before it scrolls.
    private let visibleSpaces = 8
    /// The pill's width: rail plus pill stays inside the narrowest regular-width sidebar column, so the pill opens
    /// inward over the column's free width without being clipped. The rail never widens to fit it.
    private let pillWidth: CGFloat = 184

    private var geometry: CompactSidebarGeometry { CompactSidebarGeometry(edge: edge) }
    private var layout: CompactRailLayout { CompactRailLayout(order: order) }

    private var currentSpace: CompactSpace? {
        (selectedSpaceID.flatMap { id in spaces.first { $0.id == id } }) ?? spaces.first
    }

    private var spaceColor: Color { currentSpace?.color ?? ZigzagChrome.tint }

    var body: some View {
        ZStack(alignment: edge == .leading ? .topLeading : .topTrailing) {
            // The column's free width: a tap here, away from the rail, puts a tap-opened pill away.
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { collapse() }

            VStack(spacing: 4) {
                ForEach(layout.entries(tabIDs: model.tabs.map(\.id)), id: \.self) { entry in
                    row(for: entry)
                }
            }
            .padding(.vertical, 10)
            .frame(width: railWidth, alignment: Alignment(horizontal: geometry.pinnedStackSide.outerAlignment,
                                                          vertical: .center))
            .frame(maxHeight: .infinity, alignment: order == .topDown ? .top : .bottom)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity,
               alignment: edge == .leading ? .topLeading : .topTrailing)
        // Leaving the sidebar's column collapses a hover-opened pill. A tap-opened one stays until a tap elsewhere,
        // so it can be used on a touch-only device.
        .onHover { inside in
            if !inside { leftColumn() }
        }
    }

    @ViewBuilder
    private func row(for entry: CompactRailEntry) -> some View {
        switch entry {
        case .space:
            if let space = currentSpace {
                spaceRow(space)
            }
        case .tab(let id):
            if let tab = model.tabs.first(where: { $0.id == id }) {
                tabRow(tab)
            }
        case .action(let action):
            actionRow(action)
        }
    }

    // MARK: Space selector

    private func spaceRow(_ space: CompactSpace) -> some View {
        let entry = CompactRailEntry.space
        return railRow(entry: entry, pill: { spacePill }) {
            Button { toggle(entry) } label: {
                // The chevron is the control nearest the screen edge; the dot marks the space; the name reads toward
                // the page. One builder mirrors all three without touching a glyph or a letter.
                mirroredRow(spacing: 3,
                            outer: { chevron },
                            middle: { spaceDot(space) },
                            inner: { spaceName(space, compact: true) }) {
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 4)
                .frame(width: railWidth - 4, height: 30)
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Space, \(space.name)")
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.up.chevron.down")
            .font(.system(size: 7, weight: .semibold))
            .foregroundStyle(Color.secondary)
    }

    private var spacePill: some View {
        let listHeight = min(CGFloat(spaces.count), CGFloat(visibleSpaces)) * 30 + 8
        let pillWidth = CompactSpacePillWidth.width(names: spaces.map(\.name), measure: Self.measureSpaceName)
        return ScrollView(.vertical) {
            VStack(alignment: geometry.titleAlignment, spacing: 0) {
                ForEach(spaces) { space in
                    Button { choose(space) } label: {
                        // The dot is the row's marker and sits on the outside; the name reads toward the page. The
                        // row mirrors as a whole, so the dot stays by the same screen edge and the name is not
                        // reversed.
                        mirroredRow(spacing: 8,
                                    outer: { spaceDot(space) },
                                    middle: { spaceName(space) },
                                    inner: { if space.id == currentSpace?.id { currentSpaceCheck } }) {
                            Spacer(minLength: 0)
                        }
                        .frame(height: 30)
                        .padding(.horizontal, 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .frame(width: pillWidth, alignment: Alignment(horizontal: geometry.titleAlignment, vertical: .center))
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: pillWidth, height: listHeight)
        .pillSurface()
    }

    private func spaceDot(_ space: CompactSpace) -> some View {
        Circle()
            .fill(space.color)
            .frame(width: 10, height: 10)
    }

    /// A space's name: small on the rail, the pill's own size in the pill.
    private func spaceName(_ space: CompactSpace, compact: Bool = false) -> some View {
        Text(space.name)
            .font(compact ? .caption2.weight(.medium) : .subheadline)
            .foregroundStyle(compact ? Color.secondary : Color.primary)
            .lineLimit(1)
            .minimumScaleFactor(compact ? 0.75 : 1)
    }

    private var currentSpaceCheck: some View {
        Image(systemName: "checkmark")
            .font(.caption.weight(.semibold))
            .foregroundStyle(ZigzagChrome.tint)
    }

    /// The width a space's name needs at the pill's type size, for `CompactSpacePillWidth`.
    private static func measureSpaceName(_ name: String) -> CGFloat {
        let font = UIFont.preferredFont(forTextStyle: .subheadline)
        return (name as NSString).size(withAttributes: [.font: font]).width.rounded(.up)
    }

    private func choose(_ space: CompactSpace) {
        selectedSpaceID = space.id
        collapse()
    }

    // MARK: Tabs

    private func tabRow(_ tab: Tab) -> some View {
        let entry = CompactRailEntry.tab(tab.id)
        let selected = destination == .browser && model.selectedID == tab.id
        return railRow(entry: entry, pill: { tabPill(tab) }) {
            Button {
                model.select(tab)
                destination = .browser
                toggle(entry)
            } label: {
                tabTile(tab, selected: selected)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(tab.displayTitle)
        }
    }

    private func tabTile(_ tab: Tab, selected: Bool) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(selected ? spaceColor.opacity(0.20) : Color(.tertiarySystemFill))
            if selected {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(spaceColor.opacity(0.75), lineWidth: 1)
            }
            if let favicon = tab.favicon {
                Image(uiImage: favicon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 20, height: 20)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            } else {
                Text(CompactTabPill.monogram(title: tab.displayTitle, host: tab.displayHost))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(selected ? spaceColor : Color.secondary)
            }
        }
        .frame(width: tileWidth, height: tileWidth)
        .overlay(alignment: geometry.edge.outerBottomCorner) {
            if tab.isLoading {
                Circle()
                    .fill(spaceColor)
                    .frame(width: 6, height: 6)
                    .offset(x: geometry.edge.outwardBadgeNudge, y: -2)
            }
        }
        .overlay(alignment: geometry.edge.outerTopCorner) {
            if tab.isMuted {
                Image(systemName: "speaker.slash.fill")
                    .font(.system(size: 6, weight: .bold))
                    .foregroundStyle(Color.secondary)
                    .offset(x: geometry.edge.outwardBadgeNudge, y: 2)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func tabPill(_ tab: Tab) -> some View {
        let pill = CompactTabPill(tab: tab)
        return mirroredRow(spacing: 8,
                           outer: { controls(tab, pill) },
                           middle: { monogramTile(pill) },
                           inner: { titleBlock(pill) }) {
            EmptyView()
        }
        .padding(.leading, geometry.edge == .leading ? 4 : 10)
        .padding(.trailing, geometry.edge == .leading ? 10 : 4)
        .padding(.vertical, 5)
        .frame(width: pillWidth)
        .pillSurface()
    }

    /// The title and host, growing toward the page. The text keeps its own reading direction on both edges; only the
    /// side it hugs changes, so it always starts nearest the monogram and controls and grows away from them.
    private func titleBlock(_ pill: CompactTabPill) -> some View {
        let alignment = geometry.titleAlignment
        return VStack(alignment: alignment, spacing: 1) {
            Text(pill.title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.primary)
                .lineLimit(1)
            if !pill.host.isEmpty {
                Text(pill.host)
                    .font(.caption2)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
    }

    private func monogramTile(_ pill: CompactTabPill) -> some View {
        Text(pill.monogram)
            .font(.caption.weight(.semibold))
            .foregroundStyle(spaceColor)
            .frame(width: 22, height: 22)
            .background(spaceColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    /// Close and mute, on the pill's outside edge. Their order runs from the outer corner inward, so close stays by
    /// the same screen edge when the sidebar flips. The glyphs are never mirrored or renamed.
    private func controls(_ tab: Tab, _ pill: CompactTabPill) -> some View {
        HStack(spacing: 0) {
            ForEach(geometry.renderedControls, id: \.self) { control in
                switch control {
                case .mute:
                    pillButton(control.symbol(isMuted: pill.isMuted), label: control.label(isMuted: pill.isMuted)) {
                        // Per-tab UI state only: the Mac's mute reaches WebKit, this one does not yet.
                        tab.isMuted.toggle()
                    }
                case .close:
                    if pill.showsClose {
                        pillButton(control.symbol(isMuted: pill.isMuted), label: control.label(isMuted: pill.isMuted)) {
                            model.close(tab)
                            collapse()
                        }
                    }
                }
            }
        }
    }

    private func pillButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.secondary)
                .frame(width: 26, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: Pinned actions

    private func actionRow(_ action: CompactRailAction) -> some View {
        let entry = CompactRailEntry.action(action)
        return railRow(entry: entry, pill: { actionPill(action) }) {
            Button { toggle(entry) } label: {
                actionTile(action)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(action.title)
        }
    }

    private func actionTile(_ action: CompactRailAction) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(.tertiarySystemFill))
            Image(systemName: action.symbol)
                .font(.system(size: action == .newTab ? 18 : 17, weight: .regular))
                .foregroundStyle(action == .newTab ? ZigzagChrome.tint : Color.secondary)
            if action == .downloads, let count = CompactDownloadsPill(count: downloads.items.count).countText {
                Text(count)
                    .font(.system(size: 8, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 3)
                    .frame(minWidth: 13, minHeight: 13)
                    .background(ZigzagChrome.tint, in: Capsule())
                    // The count is a per-item affordance, so it sits on the tile's outer corner.
                    .offset(x: geometry.edge.outerBadgeOffset, y: -12)
            }
        }
        .frame(width: tileWidth, height: tileWidth)
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func actionPill(_ action: CompactRailAction) -> some View {
        let downloadsPill = CompactDownloadsPill(count: downloads.items.count)
        return Button { perform(action) } label: {
            // The glyph is the pill's control, so it sits on the outside; the title grows toward the page, with the
            // count after it.
            mirroredRow(spacing: 8,
                       outer: { actionGlyph(action) },
                       middle: { actionTitle(action) },
                       inner: {
                           if action == .downloads, let count = downloadsPill.countText {
                               actionCount(count)
                           }
                       }) {
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(width: pillWidth, height: 34)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(action == .downloads ? downloadsPill.accessibilityLabel : action.title)
    }

    private func actionGlyph(_ action: CompactRailAction) -> some View {
        Image(systemName: action.symbol)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(action == .newTab ? ZigzagChrome.tint : Color.secondary)
            .frame(width: 20, height: 20)
    }

    private func actionTitle(_ action: CompactRailAction) -> some View {
        Text(action.title)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Color.primary)
            .lineLimit(1)
    }

    private func actionCount(_ count: String) -> some View {
        Text(count)
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(Color.secondary)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(Color(.tertiarySystemFill), in: Capsule())
    }

    private func perform(_ action: CompactRailAction) {
        switch action {
        case .downloads:
            destination = .library(.downloads)
        case .newTab:
            model.newTab()
            destination = .browser
        }
        collapse()
    }

    // MARK: One row shape, for every entry

    /// A horizontal row read from the sidebar's outside edge inward: `outer` sits nearest the screen edge, `inner`
    /// nearest the page, and `filler` takes the leftover width at the page end.
    ///
    /// This is the only place the edge decides a position, and it draws in `geometry.rowSlots` order — the same list
    /// the tests pin — so a test failure means a real mirroring change. No glyph is flipped and no text run is
    /// reversed, so a control keeps its shape and a title keeps its reading direction.
    private func mirroredRow<Outer: View, Middle: View, Inner: View, Filler: View>(
        spacing: CGFloat,
        @ViewBuilder outer: () -> Outer,
        @ViewBuilder middle: () -> Middle,
        @ViewBuilder inner: () -> Inner,
        @ViewBuilder filler: () -> Filler
    ) -> some View {
        let slots = geometry.rowSlots
        let fillerView = filler()
        return HStack(spacing: spacing) {
            // The filler is the page-side slack, so it goes before the slots on a trailing sidebar and after them on
            // a leading one.
            if edge == .trailing { fillerView }
            slotView(slots[0], outer: outer, middle: middle, inner: inner)
            slotView(slots[1], outer: outer, middle: middle, inner: inner)
            slotView(slots[2], outer: outer, middle: middle, inner: inner)
            if edge == .leading { fillerView }
        }
    }

    @ViewBuilder
    private func slotView<Outer: View, Middle: View, Inner: View>(
        _ slot: CompactRowSlot,
        @ViewBuilder outer: () -> Outer,
        @ViewBuilder middle: () -> Middle,
        @ViewBuilder inner: () -> Inner
    ) -> some View {
        switch slot {
        case .outer: outer()
        case .middle: middle()
        case .inner: inner()
        }
    }

    /// Every row has the same width and puts its pill in the same place, so the rail reads as one column whichever
    /// end it starts from — and whichever screen edge it is on.
    ///
    /// The pill opens inward, over the column's free width, so its horizontal anchor is the outer edge. It is anchored
    /// on that outer edge and offset past the rail; the gap between the tile and the pill is inside the sidebar's
    /// column, so travelling from one to the other never leaves the column and never drops a hover-opened pill.
    ///
    /// The space pill can be tall — one row per space — so it grows away from the rail's near end: downward when the
    /// selector is at the top, upward when it is at the bottom. The other pills are one row tall and sit centred.
    private func railRow<Pill: View>(entry: CompactRailEntry,
                                     @ViewBuilder pill: () -> Pill,
                                     @ViewBuilder content: () -> some View) -> some View {
        content()
            .frame(width: railWidth)
            .overlay(alignment: Alignment(horizontal: geometry.controlSide.outerAlignment,
                                          vertical: pillAlignment(for: entry))) {
                if openEntry == entry {
                    pill()
                        .offset(x: geometry.pillOffset(railWidth: railWidth, gap: pillGap))
                }
            }
            .onHover { hovering in hover(entry, hovering: hovering) }
            .zIndex(openEntry == entry ? 1 : 0)
    }

    private func pillAlignment(for entry: CompactRailEntry) -> VerticalAlignment {
        guard case .space = entry else { return .center }
        return order == .topDown ? .top : .bottom
    }

    // MARK: Opening and closing

    private func toggle(_ entry: CompactRailEntry) {
        if openEntry == entry && pinnedByTap {
            collapse()
        } else {
            openEntry = entry
            pinnedByTap = true
        }
    }

    private func hover(_ entry: CompactRailEntry, hovering: Bool) {
        guard hovering else { return }
        openEntry = entry
        pinnedByTap = false
    }

    /// The pointer left the sidebar's column: a hover-opened pill goes away, a tap-opened one stays.
    private func leftColumn() {
        guard !pinnedByTap else { return }
        openEntry = nil
    }

    private func collapse() {
        openEntry = nil
        pinnedByTap = false
    }
}

private extension View {
    /// The pill's material, edge and lift, shared by all three kinds so they read as one control.
    func pillSurface() -> some View {
        self
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(ZigzagChrome.hairline, lineWidth: 0.5)
            }
            .shadow(color: .black.opacity(0.16), radius: 12, y: 4)
    }
}
