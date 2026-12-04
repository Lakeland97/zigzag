import CoreGraphics
import Foundation

/// The parts of the design system both apps share: the 4pt grid, radii, metrics, the sidebar's numbers, type sizes,
/// opacity, fading and shadows. Numbers only — no `NSColor`, no `NSFont`, no `NSView` — so a second UI draws to the
/// same measurements as the Mac app instead of inventing its own.
///
/// This file declares the namespace: `Tokens.Space` is one name to a caller however many files it is spread over.
/// The platform half (`Tokens.swift`) extends it with colors, fonts, symbol images and motion, whose concrete types
/// differ per platform.
enum Tokens {

    // MARK: - Spacing (4pt grid)

    enum Space {
        static let grid: CGFloat = 4
        static let x1: CGFloat = 4
        static let x2: CGFloat = 8
        static let x3: CGFloat = 12
        static let x4: CGFloat = 16
        static let x5: CGFloat = 20
        static let x6: CGFloat = 24
        static let x8: CGFloat = 32
        static let x10: CGFloat = 40
        static let x12: CGFloat = 48
        static let x16: CGFloat = 64
        /// The height of a compact button in forms and panels.
        static let x7Height: CGFloat = 28

        /// Rounds a value onto the 4pt grid.
        static func snap(_ value: CGFloat) -> CGFloat { (value / grid).rounded() * grid }
    }

    // MARK: - Corner radii

    /// One scale, a step apart: small 4, control 6, field 8, row 10, tile 12, panel 14, large 16.
    enum Radius {
        /// The web page card. Concentric with the window corner at an 8pt inset.
        static let card: CGFloat = 8
        /// The window's own corner. A page that meets the window's edges takes it, so the two curves match.
        static let window: CGFloat = 16
        /// The page's corners beside the sidebar when it meets the window's edges: the window's own curve, so all four
        /// of the page's corners match.
        static let attached: CGFloat = window
        /// A row in a floating list or on a page. The sidebar's rows are tighter (`Sidebar.rowRadius`).
        static let row: CGFloat = 10
        /// A glass tile (`GlassTile`).
        static let tile: CGFloat = 12
        static let control: CGFloat = 6
        /// Fields, pills, menu buttons and filter segments: a step rounder than a plain control.
        static let field: CGFloat = 8
        static let small: CGFloat = 4
        /// Grouped cards on a window's background: Settings and Passwords groups, the site panel's sections.
        static let group: CGFloat = 10
        /// Floating surfaces: command bar, previews, menus.
        static let panel: CGFloat = 14
        /// Large floating surfaces that hold rounded things of their own: the tab switcher, Reader's options, the tour.
        static let large: CGFloat = 16
        static let thumbnail: CGFloat = 8
    }

    // MARK: - Layout metrics

    enum Metric {
        static let cardInset: CGFloat = Space.x2
        /// From a floating panel's edge to a row's wash that meets it, on every side: concentric at `Radius.row`.
        static let panelInset: CGFloat = Radius.panel - Radius.row
        /// From a floating panel's edge to an icon button in its corner: concentric at `Radius.control`.
        static let panelButtonInset: CGFloat = Radius.panel - Radius.control
        /// The gap between split panes whose page meets the window's edges (borderless beside the sidebar).
        static let paneGutter: CGFloat = Space.x1
        static let sidebarWidth: CGFloat = 240
        /// The narrowest the sidebar gets: room for the traffic lights and the toolbar's four icon buttons.
        static let sidebarMinWidth: CGFloat = 216
        static let sidebarMaxWidth: CGFloat = 400
        static let sidebarPadding: CGFloat = Space.x2
        /// A sidebar row: relaxed, with room around 14pt text. With `rowGap` the rows sit 36pt apart.
        static let rowHeight: CGFloat = Space.x8 + 2
        static let rowGap: CGFloat = 2
        /// A section's quiet label (the space's name, Tabs): the label sits low, with generous room above it.
        static let sectionLabelHeight: CGFloat = Space.x8
        /// Hit targets: one size for every icon button you reach for (the toolbar, the bottom bar, a pane's header,
        /// the find bar, a panel's close), and a compact one for buttons inside a row or a field (a tab's close, the
        /// address's Reader). The hover fill shows the whole target.
        static let iconButton: CGFloat = Space.x8
        static let compactIconButton: CGFloat = Space.x6
        /// One control height on pages and in panels: pill buttons, dropdowns, the search field, a menu's rows.
        static let controlHeight: CGFloat = Space.x7Height
        /// A row's picture: a favicon, or a symbol (`Symbol.row`) in its place. The same in the sidebar, on pages,
        /// in panels and in the command bar, so rows line up wherever they are.
        static let favicon: CGFloat = 18
        static let sectionGap: CGFloat = Space.x4
        /// With the sidebar hidden, the strip just inside the window's edge where the pointer brings it out.
        static let edgeRevealWidth: CGFloat = Space.x2
        /// How far out past that edge the pointer still counts as at it: room to overshoot onto the desktop or the
        /// next display, as a hand reaching for the edge does with another screen beside the window (a report: a
        /// slow move stopping 54pt over left the sidebar hidden at 32), and no more, so a pointer on its way well into
        /// the other screen leaves the sidebar be.
        static let edgeRevealReach: CGFloat = Space.x16 + Space.x4
        static let resizeHandleWidth: CGFloat = Space.x2
        /// How far past a drawn edge you drag (the sidebar's, a split's line) the pointer still takes it, into a page;
        /// half that on a page's scroll bar side, so the scroll bar stays the page's (#362).
        static let dragReach: CGFloat = Space.x1
        /// How far into the sidebar its edge takes the pointer: the empty strip beside its rows, and a little of them.
        static var sidebarDragReach: CGFloat { Sidebar.edge + Space.x1 }
        static let hairline: CGFloat = 1
        /// Keyboard focus: the ring's width, and its gap outside the control.
        static let focusRing: CGFloat = 2
        static let focusGap: CGFloat = 2
        /// A drop target's accent edge (`Color.dropAlpha`), and how far a split's half sits inside the row or tile
        /// it would open beside.
        static let dropEdge: CGFloat = 1.5
        static let dropInset: CGFloat = 3
        /// Zigzag's switch (`Toggle`): track and knob.
        static let toggleSize = CGSize(width: 34, height: 20)
        static let toggleKnob: CGFloat = 14
        /// A field being typed in or recording: the accent ring's width.
        static let fieldRing: CGFloat = 1.5
        /// A list's bullet (What's New).
        static let bullet: CGFloat = 5
        static let commandBarWidth: CGFloat = 640
        static let commandBarFieldHeight: CGFloat = Space.x12 + Space.x2
        static let commandBarRowHeight: CGFloat = Space.x10
        static let commandBarMaxRows: Int = 8
        static let previewWidth: CGFloat = 320
        static let switcherThumbWidth: CGFloat = 224
        /// The narrowest a Control+Tab card gets before the cards go into rows: its title still reads.
        static let switcherThumbMinWidth: CGFloat = 184
        /// How far a zoomed pane's card sits in from the page area's edges.
        static let zoomInsetRatio: CGFloat = 0.08
        static let findBarWidth: CGFloat = 320
        static let popupDefaultSize = CGSize(width: 520, height: 640)
        /// Zigzag Mini, for one page opened from another app: big enough to read, small enough to stay out of the way.
        static let miniWindowSize = CGSize(width: 900, height: 640)
        /// The smallest Zigzag Mini gets: its strip's lights, its space and its button, over a page you can read.
        static let miniWindowMinSize = CGSize(width: 360, height: 260)
        /// Zigzag Mini's strip on top: as slim as a split view pane's, the traffic lights centered in it.
        static let miniStripHeight: CGFloat = Pane.height
        /// A Mini docked in a page opens at the old Peek's size: 8% of the page card in from each side, a little
        /// less above and below.
        static let miniPeekInsetRatio: CGFloat = 0.08
        /// The space's color around Zigzag Mini's page, on its sides and below: a thin, even frame.
        static let miniFrame: CGFloat = Space.x1 + 2
        /// ⌘L's command bar over Zigzag Mini's strip, at its widest before you type.
        static let miniAddressWidth: CGFloat = 480
        static let windowDefaultSize = CGSize(width: 1280, height: 820)
        /// A site installed as an app, the first time it opens: a working window, smaller than the browser's.
        static let webAppWindowSize = CGSize(width: 1120, height: 760)
        /// An installed app with its toolbar off: the title bar it doesn't draw, which the traffic lights center in
        /// and which moves the window around them.
        static let webAppTitleBarHeight: CGFloat = 28
        /// The same, across the rest of the top: a band thin enough to leave the page's own controls under it alone.
        static let webAppDragBand: CGFloat = Space.x2
        static let windowMinSize = CGSize(width: 560, height: 400)
        static let deskCardWidth: CGFloat = 176
        static let deskCardMaxWidth: CGFloat = 440
        /// A toast, a floating capsule at the page's top; its action is a pill this tall, inset evenly.
        static let toastHeight: CGFloat = Space.x8 + Space.x1
        static let toastButtonHeight: CGFloat = Space.x7Height
        /// Find bar height matches a toast, so a toast beside it lines up; its buttons match a toast's action.
        static let findBarHeight: CGFloat = toastHeight
        static let findBarButton: CGFloat = toastButtonHeight
        /// Where a hovered link goes: the small floating capsule in the page's bottom-left corner.
        static let linkStatusHeight: CGFloat = Space.x6
        /// A keycap (`KeyCap`): Return on a chosen result, Tab beside "Search YouTube".
        static let keyCapHeight: CGFloat = Space.x5 - 2
        /// A small round button floating over a page edge on its own (swipe arrows, the stand-in Downloads button).
        static let floatingButton: CGFloat = Space.x8 + Space.x1
        /// A tab preview's caption under the picture.
        static let previewCaptionHeight: CGFloat = Space.x12
        /// Capture's toolbar (⇧⌘2): a capsule of control-height buttons, `Space.x1 + 2` in from its edge.
        static let captureToolbarHeight: CGFloat = controlHeight + (Space.x1 + 2) * 2
        /// The round grips on a captured area's corners and sides.
        static let captureHandle: CGFloat = Space.x2 + 1
        /// A drag shorter than this either way is a click, not an area.
        static let captureMinSide: CGFloat = Space.x2
        /// The card that shows a capture, and the tallest its picture gets.
        static let capturePreviewWidth: CGFloat = 240
        static let capturePreviewMaxImage: CGFloat = 160
    }

    // MARK: - Pages

    /// Zigzag's built-in pages (History, Settings) and, from here on, its other surfaces: one plain surface, the
    /// small wordmark and a semibold title at the top left, the search field and actions at the top right, quiet
    /// rows under it. History's CSS is generated from these values (`PageStyle`), so the two never drift.
    /// The sidebar's own proportions: compact and precise, in the spirit of Linear and shadcn on the window's glass.
    /// 13pt rows 30 tall, 16pt favicons, small favorites as many to a row as fit, 26pt toolbar buttons with 14pt glyphs. Nothing
    /// bigger than its role needs. Light structure, always visible: faint fills and 1px edges on the address and the
    /// favorites, a clear fill on the row you're on. One left edge runs down it: the traffic lights and every icon at
    /// 12pt, every title and label at 36pt. Pages (Settings, History) keep the calmer app scale (`Metric`,
    /// `TypeSize.row`).
    enum Sidebar {
        /// Settings › Appearance › Sidebar size (#183, #361), as macOS's own Sidebar icon size: the rows' text, icons
        /// and heights, the space's name, the favorites' tiles and the address, all together. Medium is the sizes
        /// written here; the toolbar's buttons, the traffic lights and the gaps between things stay as they are.
        enum Size: String, CaseIterable {
            case small, medium, large
            /// The size you set, as a percentage of Medium.
            case custom

            var scale: CGFloat {
                switch self {
                case .small: 0.9
                case .medium: 1
                case .large: 1.15
                case .custom: Sidebar.customScale
                }
            }
        }

        /// The sidebar's scale now: its size's, and for Custom, the percentage set.
        static var scale: CGFloat { current.scale }

        /// The custom size's percents, 80 to 150 by 5: what the − and + beside Sidebar size step through.
        static let customSteps: [CGFloat] = stride(from: 80, through: 150, by: 5).map { CGFloat($0) / 100 }

        /// The custom size's scale, 0.8 to 1.5: written back in whole percents within that range, so every size it
        /// makes is one the sidebar can lay out. Every part of the sidebar lays itself out again when it changes.
        static var customScale: CGFloat {
            get { CGFloat(customPercent) / 100 }
            set {
                let percent = min(max(Int((newValue * 100).rounded()), 80), 150)
                guard percent != customPercent else { return }
                customPercent = percent
                UserDefaults.standard.set(percent, forKey: "SidebarSizePercent")
                // Another size doesn't read it, so nothing would move.
                if current == .custom { NotificationCenter.default.post(name: sizeChanged, object: nil) }
            }
        }

        static var size: Size {
            get { current }
            set {
                guard newValue != current else { return }
                current = newValue
                UserDefaults.standard.set(newValue.rawValue, forKey: "SidebarSize")
                NotificationCenter.default.post(name: sizeChanged, object: nil)
            }
        }
        /// Posted after `size` changes: the sidebar and the addresses set their rows again.
        static let sizeChanged = Notification.Name("SidebarSizeChanged")
        /// Read once: the sidebar asks for its sizes on every layout.
        private static var current: Size = UserDefaults.standard.string(forKey: "SidebarSize").flatMap(Size.init(rawValue:)) ?? .medium
        /// A custom percentage as kept: 100 if none was kept, and within 80 to 150.
        static func keptCustomPercent(_ stored: Int?) -> Int { min(max(stored ?? 100, 80), 150) }
        /// Custom's percentage, read once and written as it changes.
        /// `integer(forKey:)` also reads it when it was set as text, like `-SidebarSizePercent 120` at launch.
        private static var customPercent = keptCustomPercent(UserDefaults.standard.object(forKey: "SidebarSizePercent") == nil ? nil
            : UserDefaults.standard.integer(forKey: "SidebarSizePercent"))

        /// A Medium size at the size chosen, in whole points.
        static func scaled(_ value: CGFloat, for size: Size? = nil) -> CGFloat { (value * (size?.scale ?? scale)).rounded() }
        /// The same for a height or an icon, in even points, so what's centered in it lands on whole points.
        static func scaledEven(_ value: CGFloat, for size: Size? = nil) -> CGFloat { (value * (size?.scale ?? scale) / 2).rounded() * 2 }

        /// From the sidebar's edges to its rows, favorites and address.
        static let edge: CGFloat = 6
        /// The icon column (12), from the sidebar's leading edge.
        static var iconColumn: CGFloat { edge + rowInset }
        /// A row's title (tabs, pinned pages, folders, New Tab) and the address's host.
        static var rowText: CGFloat { scaled(TypeSize.body) }
        /// A section's label ("Personal", "Tabs", Clear): small, medium, muted.
        static var labelText: CGFloat { scaled(TypeSize.small) }
        /// A row, and the gap between two: rows sit 32pt apart.
        static var rowHeight: CGFloat { scaledEven(30) }
        static let rowGap: CGFloat = 2
        /// A row's favicon, or the symbol in its place.
        static var favicon: CGFloat { scaledEven(16) }
        static func favicon(for size: Size) -> CGFloat { scaledEven(16, for: size) }
        /// Minimum title width in a split row; narrower shows only the icon.
        static func splitTitleMin(for size: Size? = nil) -> CGFloat { scaled(20, for: size) }
        /// From a row's edge to its icon, and from the icon to its title's first letter.
        static let rowInset: CGFloat = 6
        static let iconGap: CGFloat = Space.x2
        /// From a title's last letter to a symbol in its line (a tab's speaker): a word space at the title's size.
        static let inlineGlyphGap: CGFloat = 4.5
        /// The corners of small things in the sidebar: a row's fill, a favorite, a button.
        static let rowRadius: CGFloat = Radius.control
        /// A row's own small buttons (a tab's close and mute): a 20pt target, an 11pt glyph.
        static var rowButton: CGFloat { scaledEven(20) }
        static var rowGlyph: CGFloat { scaled(11) }
        /// Developer Mode's mark on a tab's icon (#141): a round chip on the icon's bottom-trailing corner, its side a
        /// share of the icon's (so it scales with every sidebar size and a favorite's larger icon), reaching
        /// `developerBadgeOverhang` of its side past the icon's corner, with the mode's hammer knocked out of it at
        /// `developerGlyphShare` of the chip. The icon (and its ring, its loader) is cut away round it by
        /// `developerBadgeGap`, so the chip stands clear on any ground.
        static let developerBadgeShare: CGFloat = 0.5
        static let developerBadgeOverhang: CGFloat = 0.3
        static let developerGlyphShare: CGFloat = 0.72
        static let developerBadgeGap: CGFloat = 1
        /// A live folder's chip has the feed mark in it: its box `feedMarkShare` of the chip, its lines `feedLineShare`.
        static let feedMarkShare: CGFloat = 0.64
        static let feedLineShare: CGFloat = 0.12
        /// A section label's slot, the label low in it.
        static var labelHeight: CGFloat { scaledEven(24) }
        /// The space's name over its pinned tabs: larger and light, the one heading in the sidebar, with room above it.
        static var spaceNameText: CGFloat { scaled(26) }
        static var spaceNameHeight: CGFloat { scaledEven(36) }
        /// Tracking for the space's name, in points: display type sits tighter.
        /// A space key in the bottom bar: a small rounded key with its number, 4pt between keys.
        static let spaceKey: CGFloat = 18
        /// Between the favorites and the list.
        static let sectionGap: CGFloat = Space.x3

        /// Favorites: as many to a row as fit at least `favoriteMinWidth` wide (three at the sidebar's usual width,
        /// four from about 255, up to `favoriteMaxColumns`), or as many as chosen in Settings; soft tiles.
        static var favoriteMinWidth: CGFloat { scaled(56) }
        /// The narrowest a favorite gets so its row comes out whole instead of leaving one tile alone below.
        static var favoriteTightWidth: CGFloat { scaled(46) }
        static let favoriteMaxColumns = 6
        static var favoriteHeight: CGFloat { scaledEven(36) }
        static var favoriteIcon: CGFloat { scaledEven(18) }
        static let favoriteGap: CGFloat = 6
        static let favoriteRadius: CGFloat = Radius.field
        /// A favorite's close chip, tucked inside its top-right corner.
        static let favoriteClose: CGFloat = 14
        static let favoriteCloseGlyph: CGFloat = 7
        static let favoriteCloseInset: CGFloat = 3
        /// A favorite's speaker badge: its side as a share of the icon's, and its glyph's point size.
        static let favoriteSpeakerShare: CGFloat = 0.55
        static let favoriteSpeakerGlyph: CGFloat = 8

        /// The top row: the traffic lights' center line, from the sidebar's top, and every toolbar glyph's.
        static let lightsCenter: CGFloat = 22
        /// Where the traffic lights start: the icon column.
        static var lightsX: CGFloat { iconColumn }
        /// From the last traffic light to the sidebar toggle's glyph.
        static let lightsGap: CGFloat = Space.x3
        /// Toolbar and bottom bar buttons: 26pt targets, 14pt glyphs, 6pt corners.
        static let button: CGFloat = 26
        static let glyph: CGFloat = 14

        /// The address: a 30pt field with 8pt corners, the favorites' faint fill, the host on the rows' icon column; its
        /// own buttons 14pt glyphs, the toolbar's 26pt when they stand alone in the bar above the page.
        static let addressTop: CGFloat = 40
        static var addressHeight: CGFloat { scaledEven(30) }
        static let addressRadius: CGFloat = Radius.field
        static let addressButton: CGFloat = button
        static let addressGlyph: CGFloat = glyph
        /// The room the site's name always keeps: pinned extensions give way before it gets narrower.
        static var addressMinText: CGFloat { scaled(72) }
        /// An extension's icon in the address: a site's icon's size, so it reads as big as the field's glyphs.
        static let addressIcon: CGFloat = 16
        /// The mark on a pinned extension's tile in Site Controls: a 12pt round chip, the count pill's height, with a
        /// 7pt glyph in it.
        static let pinMark: CGFloat = 12
        static let pinMarkGlyph: CGFloat = 7

        /// The bottom bar: 26pt buttons, 4pt from its edges, a space key (`spaceKey`) for each space.
        static let bottomBarHeight: CGFloat = 34
        /// A space's icon in the bottom bar (#210, #238), scaled like favorite icons (16, 18, 20).
        static var spaceIcon: CGFloat { spaceIcon(for: current) }
        static func spaceIcon(for size: Size) -> CGFloat { (18 * size.scale / 2).rounded() * 2 }
        /// Each space's target in the bottom bar: a toolbar button, and from Large up a little more round its larger icon,
        /// as tall as the bar leaves room for. Past Large, the room its icon needs.
        static var spaceTarget: CGFloat { spaceTarget(for: current) }
        static func spaceTarget(for size: Size) -> CGFloat { max(size.scale >= Size.large.scale ? 28 : button, spaceIcon(for: size) + spaceIconRoom) }
        /// Padding around a space icon; the row scrolls before icons shrink (#238).
        static let spaceIconRoom: CGFloat = 4
        /// Each space target's width for `count` spaces: `spaceTarget` when they fit, narrower down to the icon (or
        /// `smallest` for dots), then the row scrolls.
        static func spaceKeyWidth(available: CGFloat, count: Int, hasIcons: Bool, smallest: CGFloat, size: Size) -> CGFloat {
            let least = hasIcons ? max(smallest, spaceIcon(for: size) + spaceIconRoom) : smallest
            return max(least, min(spaceTarget(for: size), floor(available / CGFloat(max(count, 1)))))
        }
        /// The now-playing card above the bottom bar: a row's height, at every size.
        static var nowPlayingHeight: CGFloat { rowHeight }
        /// Two lines with row padding.
        static var updateCardHeight: CGFloat { scaledEven(44) }
        /// Plus the progress bar.
        static var updateCardBusyHeight: CGFloat { scaledEven(56) }
    }

    /// The strip on top of each pane in split view: 30 tall, 24pt buttons with 13pt glyphs, the address in a 22pt
    /// pill at 12pt.
    enum Pane {
        static let height: CGFloat = 30
        static let button: CGFloat = 24
        static let glyph: CGFloat = 13
        /// The page's icon in a strip: a favicon at the sidebar's Medium size, whatever size the sidebar is.
        static let favicon: CGFloat = 16
        static let addressText: CGFloat = TypeSize.label
        static let addressHeight: CGFloat = 22
        /// A slim window strip's buttons (Zigzag Mini, pop-ups, installed apps): the address's height, so every
        /// hover box sits as far from the strip's edges as from the next one (`stripGap`).
        static let stripButton: CGFloat = addressHeight
        static let stripGap: CGFloat = Space.x1
        /// The least room a pane's address keeps before its strip folds its own buttons away (as the sidebar's
        /// address keeps for its host).
        static let addressMinWidth: CGFloat = 72
    }

    enum Page {
        /// The page's edge to its content, and to the header's wordmark.
        static let gutter: CGFloat = Space.x6 + Space.x1
        /// The same, when the page is narrow (half of a split, a small window).
        static let narrowGutter: CGFloat = Space.x4
        /// Narrower than this, a page uses `narrowGutter`.
        static let narrowWidth: CGFloat = 640
        /// The header: its top and bottom padding, and the height of what's in it (title, search, buttons).
        static let headerTop: CGFloat = Space.x4
        static let headerBottom: CGFloat = Space.x3
        static let controlHeight: CGFloat = Metric.controlHeight
        static var headerHeight: CGFloat { headerTop + controlHeight + headerBottom }
        /// The widest the content gets; past it the page centers it.
        static let maxWidth: CGFloat = 880
        /// A row in a list: History's pages, Settings' sections. The sidebar's row, so the two read alike.
        static let rowHeight: CGFloat = Metric.rowHeight
        /// How far a row's hover fill reaches past its text, on each side.
        static let rowInset: CGFloat = Space.x2 + 2
        /// The wordmark in the header: about the title's cap height, so the two read as one line.
        static let wordmarkHeight: CGFloat = 16
        /// The search field in the header.
        static let searchWidth: CGFloat = 280
        /// A column of sections at the left (Settings).
        static let columnWidth: CGFloat = 240
        /// A row in a group on a page (Settings): one line of text, or more with its explanation under it.
        static let groupRowHeight: CGFloat = Space.x10 + Space.x1
        /// From a group's edge to the text and controls in its rows, and above and below a row's two lines.
        static let groupPad: CGFloat = Space.x4
        static let groupRowPad: CGFloat = Space.x3
        /// Between one group on a page and the next section.
        static let groupGap: CGFloat = Space.x6
        /// A page in a window of its own (Passwords): the strip its traffic lights sit in, above the header.
        static let windowTop: CGFloat = Space.x6 + Space.x1
        /// The middle column of a three-part page: the list of things in the chosen section (Passwords' logins).
        static let listWidth: CGFloat = 300
        /// A row of the middle list: a title over a quiet second line.
        static let tallRowHeight: CGFloat = Space.x10 + Space.x1
        /// The text column of a detail pane, so a wide window doesn't stretch its lines.
        static let detailWidth: CGFloat = 520
    }

    // MARK: - The guided tour

    /// The tour's card at the page's bottom: the step's keys, what to do and why, a recording above when there is
    /// one; and the last step, a note with the wordmark across its top.
    enum Tour {
        static let cardWidth: CGFloat = 440
        /// As narrow as a step's card gets, in a narrow window.
        static let minCardWidth: CGFloat = 280
        /// A step's card: one height with or without the line under the title, so it never jumps; a key's padding
        /// all round.
        static let rowHeight: CGFloat = keySide + Space.x4 * 2
        static let rowWithNoteHeight: CGFloat = rowHeight
        /// A key to press, drawn as `KeyCap` draws one, larger: at least this wide and tall, `Space.x1` from the next.
        static let keySide: CGFloat = Space.x8
        static let keyGap: CGFloat = Space.x1
        /// The done mark in place of the keys.
        static let checkSide: CGFloat = Space.x5
        /// The last step: its width, padding, the band the wordmark sits in, and the wordmark's height.
        static let finalWidth: CGFloat = 380
        static let finalPad: CGFloat = Space.x8
        static let finalWordmark: CGFloat = Space.x8 + 2
        static let finalTitleHeight: CGFloat = Space.x8 + 2
        /// The ring around what to click: the keyboard focus ring's width and gap, its outer edge `ringOutset` out,
        /// and round below this size.
        static let ringWidth: CGFloat = Metric.focusRing
        static let ringGap: CGFloat = Metric.focusGap
        static let ringOutset: CGFloat = ringGap + ringWidth
        static let ringRoundBelow: CGFloat = 44
    }

    // MARK: - Empty states

    /// A page with nothing to show yet (History, Passwords, the error page): the wordmark faded almost away, a quiet
    /// line under it, maybe one action. The same on every page, native or HTML (`PageStyle` passes these on).
    enum EmptyState {
        static let markWidth: CGFloat = 120
        static let markOpacity: CGFloat = 0.08
        /// Mark to text, and text to the action.
        static let markGap: CGFloat = Space.x4
        static let actionGap: CGFloat = Space.x6
        /// The widest the text runs.
        static let textWidth: CGFloat = 360
        /// A search that finds nothing: its one line this far below the top of where the results go.
        static let noMatchTop: CGFloat = 96

        /// The top of the no-match line in `area` (flipped): `noMatchTop` down, or the middle of a shorter area.
        static func noMatchY(in area: CGRect, lineHeight: CGFloat) -> CGFloat {
            round(min(area.minY + noMatchTop, area.midY - lineHeight / 2))
        }
    }

    // MARK: - Dialogs

    /// Every question Zigzag asks over a window or a page (a confirmation, saving a password, a permission, adding
    /// an extension): one floating panel, the same padding, the same header and the same row of pill buttons.
    enum Dialog {
        static let width: CGFloat = 360
        /// From the panel's edge to everything in it.
        static let padding: CGFloat = Space.x5
        /// The picture at the start of the header: a site's icon, an extension's, or a symbol on a soft circle.
        static let iconSide: CGFloat = Space.x8
        /// Between the header and what's under it, and before the buttons.
        static let gap: CGFloat = Space.x4
        /// The space between two buttons in the row.
        static let buttonGap: CGFloat = Space.x2
        /// The narrowest a button in the row gets, so a short "OK" still reads as a button.
        static let minButtonWidth: CGFloat = Space.x16 + Space.x4
    }

    // MARK: - Brand moments

    /// First run, the welcome and the import window: the brand's blue frame and what floats on it.
    enum Welcome {
        /// The wordmark on the hello screen.
        static let wordmarkHeight: CGFloat = 72
        /// The glass card a step's choice sits on.
        static let cardWidth: CGFloat = 560
        /// A step's big title, in display weight: the one place type is this large.
        static let titleSize: CGFloat = 30
        /// The count of what came over in an import: the one number set this large.
        static let countSize: CGFloat = 60
        /// A brand moment's card (onboarding's import card).
        static let cardRadius: CGFloat = 22
        /// About › Acknowledgments: wide enough for a license's lines as written.
        static let acknowledgementsSize = CGSize(width: 640, height: 600)
        /// The progress dots.
        static let dot: CGFloat = 6
        /// The main pill on a step and the welcome's one button.
        static let buttonHeight: CGFloat = Space.x10
        static let buttonWidth: CGFloat = 168
        static let groupGap: CGFloat = Space.x6 + Space.x1
    }

    // MARK: - Type (SF Pro: six roles, one scale for the whole app)

    /// Every text in Zigzag is one of these. Pages, panels and the sidebar share them: the same role is the same size
    /// everywhere. DESIGN.md has the table.
    enum TypeSize {
        /// Small print, captions, counts, a keycap.
        static let small: CGFloat = 11
        /// A section's label and a group's heading (medium, gray); a row's explanation (regular).
        static let label: CGFloat = 12
        /// Panels, forms, menus, what a button or dropdown says.
        static let body: CGFloat = 13
        /// A row's title in any list: the sidebar's rows and address, Settings' sections and rows, History's pages.
        static let row: CGFloat = 14
        /// A panel's title, a section's title on a page.
        static let heading: CGFloat = 15
        /// A page's title in its header, a big panel's title, the command bar's field.
        static let title: CGFloat = 17
        /// Display headings in heavy type (`Brand.display`): a window's or a card's one big line.
        static let display: CGFloat = 22
        /// The count on an extension's button: semibold figures in a 12pt pill.
        static let badge: CGFloat = 9
    }

    // MARK: - Opacity

    enum Opacity {
        /// Whole-control fade for disabled: text still 3:1 in light and dark. Text-only buttons use
        /// `Color.textDisabled`.
        static let disabled: CGFloat = 0.5
        /// Floor for tabs that have not been looked at in a long time.
        static let fadedFloor: CGFloat = 0.42
        /// What a panel opened over the sidebar (downloads, the site panel) sits on: stepped back, still readable,
        /// so the panel reads first without the tabs vanishing.
        static let receded: CGFloat = 0.4
    }

    // MARK: - Fading

    enum Fade {
        /// Tabs start fading after this long without being looked at.
        static let start: TimeInterval = 6 * 60 * 60
        /// ...and reach the faded floor at this age.
        static let full: TimeInterval = 4 * 24 * 60 * 60
    }

    // MARK: - The frame and the chrome on it

    /// The space's color as the window wears it: a curated color's OKLCH lightness and chroma, by day and at night.
    /// Soft enough to live with all day, colored enough that each space is unmistakably its own.
    enum Frame {
        static let lightness = 0.915
        static let chroma = 0.045
        static let darkLightness = 0.27
        static let darkChroma = 0.04
        /// The space editor's palette: a touch richer than the colors before it, by day and at night.
        static let paletteLightness = 0.915
        static let paletteChroma = 0.078
        static let paletteDarkLightness = 0.27
        static let paletteDarkChroma = 0.05
        /// How strong a new space's palette color is to a Zigzag from before the palette's own day and night depths
        /// (`SpaceColor.background(hue:intensity:)`).
        static let followingIntensity = 0.8
        static let softFollowingIntensity = 0.5
        /// The least a palette look's clear glass covers in a dark window (`SpaceInfo.clearTint`): its deep tint keeps
        /// light text readable over a light desktop.
        static let clearNightCover: CGFloat = 0.68
        /// A floating panel: near white with a breath of the space by day, a deep gray of it at night.
        static let panelLightness = 0.975
        static let panelChroma = 0.02
        static let panelDarkLightness = 0.27
        static let panelDarkChroma = 0.04
        /// The floating sidebar: how much of its glass the space's color covers, by day and at night. Enough that
        /// it's the same color as the docked sidebar over any page, and its inks keep their contrast; the page still
        /// shows through as soft color.
        static let floatingCover: CGFloat = 0.88
        static let floatingCoverDark: CGFloat = 0.9
        /// A page's quiet column (Settings' sections, Passwords' list): halfway between the frame and the white page.
        static let washLightness = 0.962
        static let washChroma = 0.016
        static let washDarkLightness = 0.235
        static let washDarkChroma = 0.016
        /// Reader's Auto paper: barely the space's hue, read as paper rather than color, lighter than a panel by day.
        static let readerLightness = 0.985
        static let readerChroma = 0.0035
        static let readerDarkLightness = 0.235
        static let readerDarkChroma = 0.005
        /// Reader's Space paper: the space's own color, held out of the middle tones and as calm as a frame.
        static let readerSpaceLightness = 0.86
        static let readerSpaceChroma = 0.05
        static let readerSpaceDarkLightness = 0.3
        static let readerSpaceDarkChroma = 0.045
    }

    // MARK: - Shadows (purposeful only)

    enum Shadow {
        /// Card: barely there, separates page from frame.
        static let cardRadius: CGFloat = 2
        static let cardOffset = CGSize(width: 0, height: -1)
        /// The page beside the sidebar: a wide, soft fall onto the sidebar.
        static let sheetRadius: CGFloat = 8
        static let sheetContact: CGFloat = 1
        /// Floating panels sit just above the page: one soft, small shadow that falls below them, never above.
        static let panelRadius: CGFloat = 16
        static let panelDrop: CGFloat = 3
        /// The selected row and a selected tile: a small, soft shadow just under them, so the card lifts off the
        /// sidebar instead of being outlined.
        static let liftRadius: CGFloat = 4
        static let liftDrop: CGFloat = 1.5
        /// A row carried to its new place: a small, crisp lift while it travels.
        static let carryRadius: CGFloat = 4
        static let carryDrop: CGFloat = 2
        /// A secondary button's faint shadow: just enough to sit on the white it's on.
        static let controlRadius: CGFloat = 1.5
        static let controlDrop: CGFloat = 0.5

        /// The drop as a layer offset: flipped views measure y downward, so the sign follows the view.
        static func panelOffset(flipped: Bool) -> CGSize { CGSize(width: 0, height: flipped ? panelDrop : -panelDrop) }
    }
}
