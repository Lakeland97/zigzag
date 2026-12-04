import Foundation
import Testing
@testable import ZigzagIOS

/// The compact rail's order: one list, read from whichever end the preference names.
struct CompactRailOrderTests {
    @Test func topDownIsSpaceThenTabsThenPinned() {
        let tabs = [UUID(), UUID()]
        let entries = CompactRailLayout(order: .topDown).entries(tabIDs: tabs)

        #expect(entries == [.space, .tab(tabs[0]), .tab(tabs[1]), .action(.downloads), .action(.newTab)])
        #expect(CompactRailLayout(order: .topDown).sections == [.space, .tabs, .pinned])
    }

    @Test func bottomUpIsTheSameListReversed() {
        let tabs = [UUID(), UUID()]
        let entries = CompactRailLayout(order: .bottomUp).entries(tabIDs: tabs)

        #expect(entries == [.action(.newTab), .action(.downloads), .tab(tabs[1]), .tab(tabs[0]), .space])
        #expect(CompactRailLayout(order: .bottomUp).sections == [.tabs, .pinned, .space])
    }

    @Test func invertingTwiceIsTheOriginalOrder() {
        let tabs = [UUID(), UUID(), UUID()]
        let topDown = CompactRailLayout(order: .topDown).entries(tabIDs: tabs)
        let bottomUp = CompactRailLayout(order: .bottomUp).entries(tabIDs: tabs)

        #expect(Array(bottomUp.reversed()) == topDown)
    }

    @Test func downloadsStackAboveThePlusGoingDown() {
        #expect(CompactRailLayout(order: .topDown).pinnedActions == [.downloads, .newTab])
        #expect(CompactRailLayout(order: .bottomUp).pinnedActions == [.newTab, .downloads])
    }

    @Test func theSpaceSelectorSitsAtTheEndOppositeTheActions() {
        let tabs = [UUID()]
        let topDown = CompactRailLayout(order: .topDown).entries(tabIDs: tabs)
        let bottomUp = CompactRailLayout(order: .bottomUp).entries(tabIDs: tabs)

        #expect(topDown.first == .space)
        #expect(topDown.last == .action(.newTab))
        #expect(bottomUp.first == .action(.newTab))
        #expect(bottomUp.last == .space)
    }

    @Test func anEmptyModelStillHasASpaceAndThePinnedActions() {
        let entries = CompactRailLayout(order: .topDown).entries(tabIDs: [])
        #expect(entries == [.space, .action(.downloads), .action(.newTab)])
    }
}

/// What a tab's pill says and offers.
@MainActor
struct CompactTabPillTests {
    private func tab(title: String, url: String?) -> Tab {
        let tab = Tab(page: FakeWebPage())
        tab.title = title
        tab.url = url.flatMap(URL.init(string:))
        return tab
    }

    @Test func aPageShowsItsTitleHostAndCloseButton() {
        let pill = CompactTabPill(tab: tab(title: "Example Guide", url: "https://www.example.com/guide"))

        #expect(pill.title == "Example Guide")
        #expect(pill.host == "example.com")
        #expect(pill.showsClose)
    }

    @Test func anUnmutedTabOffersMuteAndAMutedTabOffersUnmute() {
        let open = tab(title: "Example", url: "https://example.com")
        #expect(!CompactTabPill(tab: open).isMuted)
        #expect(CompactPillControl.mute.label(isMuted: open.isMuted) == "Mute")

        open.isMuted = true
        #expect(CompactTabPill(tab: open).isMuted)
        #expect(CompactPillControl.mute.label(isMuted: open.isMuted) == "Unmute")
    }

    @Test func theMonogramPrefersTheHostThenTheTitle() {
        #expect(CompactTabPill.monogram(title: "Example Guide", host: "example.com") == "E")
        #expect(CompactTabPill.monogram(title: "New Tab", host: "") == "N")
    }

    @Test func aNewTabHasNoHostButStillATitle() {
        let pill = CompactTabPill(tab: tab(title: "", url: nil))
        #expect(pill.host.isEmpty)
        #expect(pill.title == "New Tab")
        #expect(pill.monogram == "N")
    }
}

/// The downloads pill's count, which the rail and the pill share.
struct CompactDownloadsPillTests {
    @Test func theCountOnlyAppearsWhenThereIsSomething() {
        #expect(CompactDownloadsPill(count: 0).countText == nil)
        #expect(CompactDownloadsPill(count: 3).countText == "3")
    }

    @Test func theSpokenLabelAgreesWithTheCount() {
        #expect(CompactDownloadsPill(count: 1).accessibilityLabel == "Downloads, 1 item")
        #expect(CompactDownloadsPill(count: 2).accessibilityLabel == "Downloads, 2 items")
    }
}

/// The space pill sizes to its names, not to the rail, and stops at a maximum.
struct CompactSpacePillWidthTests {
    /// A stand-in for text measurement: one point per character.
    private func measure(_ name: String) -> CGFloat { CGFloat(name.count) }

    @Test func aShortListOfNamesUsesTheMinimum() {
        #expect(CompactSpacePillWidth.width(names: ["A", "B"], measure: measure) == CompactSpacePillWidth.minimum)
    }

    @Test func theLongestNameSetsTheWidth() {
        // Long enough to pass the minimum but short enough to stay under the cap.
        let name = String(repeating: "x", count: 80)
        let width = CompactSpacePillWidth.width(names: ["Home", name], measure: measure)
        #expect(width == 80 + CompactSpacePillWidth.chrome)
    }

    @Test func aVeryLongNameIsCapped() {
        let width = CompactSpacePillWidth.width(names: [String(repeating: "x", count: 400)], measure: measure)
        #expect(width == CompactSpacePillWidth.maximum)
    }

    @Test func noSpacesStillGetsAUsablePill() {
        #expect(CompactSpacePillWidth.width(names: [], measure: measure) == CompactSpacePillWidth.minimum)
    }
}

/// The sidebar's controls live on its outside edge, and only their positions change when the edge flips.
struct CompactSidebarEdgeTests {
    @Test func controlsSitOnTheOutsideEdge() {
        #expect(CompactSidebarGeometry(edge: .leading).controlSide == .leading)
        #expect(CompactSidebarGeometry(edge: .trailing).controlSide == .trailing)
    }

    @Test func theTitleGrowsTowardThePage() {
        #expect(CompactSidebarGeometry(edge: .leading).titleGrowth == .trailing)
        #expect(CompactSidebarGeometry(edge: .trailing).titleGrowth == .leading)

        // The text hugs the monogram and controls, then runs toward the page.
        #expect(CompactSidebarGeometry(edge: .leading).titleAlignment == .leading)
        #expect(CompactSidebarGeometry(edge: .trailing).titleAlignment == .trailing)
    }

    @Test func thePinnedStackSitsOnTheOutsideEdge() {
        #expect(CompactSidebarGeometry(edge: .leading).pinnedStackSide == .leading)
        #expect(CompactSidebarGeometry(edge: .trailing).pinnedStackSide == .trailing)
    }

    @Test func theChevronSitsOnTheOutsideEdge() {
        #expect(CompactSidebarGeometry(edge: .leading).chevronSide == .leading)
        #expect(CompactSidebarGeometry(edge: .trailing).chevronSide == .trailing)
    }

    @Test func thePillOpensInwardOnBothEdges() {
        let leading = CompactSidebarGeometry(edge: .leading)
        let trailing = CompactSidebarGeometry(edge: .trailing)

        #expect(leading.opensLeftward == false)
        #expect(trailing.opensLeftward)

        // The pill's whole span is on the page side of the rail, and never crosses to the screen edge behind it.
        let leadingSpan = leading.pillSpan(gap: 6, width: 184)
        #expect(leadingSpan.lowerBound == 6)
        #expect(leadingSpan.upperBound == 190)

        let trailingSpan = trailing.pillSpan(gap: 6, width: 184)
        #expect(trailingSpan.lowerBound == -190)
        #expect(trailingSpan.upperBound == -6)

        // Inward means over the page in both cases: right of a left rail, left of a right rail.
        #expect(leadingSpan.lowerBound > 0)
        #expect(trailingSpan.upperBound < 0)
    }

    @Test func thePillContainerStartsAtTheRailsPageSideEdge() {
        #expect(CompactSidebarGeometry(edge: .leading).pillContainerOffset(railWidth: 56) == 56)
        #expect(CompactSidebarGeometry(edge: .trailing).pillContainerOffset(railWidth: 56) == -56)
    }

    @Test func thePillOffsetCarriesItPastTheRailInward() {
        #expect(CompactSidebarGeometry(edge: .leading).pillOffset(railWidth: 56, gap: 6) == 62)
        #expect(CompactSidebarGeometry(edge: .trailing).pillOffset(railWidth: 56, gap: 6) == -62)
    }

    @Test func theControlClusterKeepsItsOrderFromTheOuterCorner() {
        let leading = CompactSidebarGeometry(edge: .leading)
        let trailing = CompactSidebarGeometry(edge: .trailing)

        #expect(leading.controlOrder == [.close, .mute])
        // The order never changes; only which physical side of the pill it is drawn on does.
        #expect(trailing.controlOrder == leading.controlOrder)
        #expect(leading.controlOrder.first == .close)
    }

    @Test func mirroringNeverRenamesOrFlipsAGlyph() {
        let leading = CompactSidebarGeometry(edge: .leading)
        let trailing = CompactSidebarGeometry(edge: .trailing)

        #expect(leading.glyphs == trailing.glyphs)
        #expect(CompactPillControl.close.symbol(isMuted: false) == "xmark")
        #expect(CompactPillControl.close.symbol(isMuted: true) == "xmark")
        #expect(CompactPillControl.mute.symbol(isMuted: false) == "speaker.wave.2")
        #expect(CompactPillControl.mute.symbol(isMuted: true) == "speaker.slash.fill")

        // The same two glyphs appear on both edges, only in mirrored positions. No glyph is renamed or swapped.
        #expect(Set(leading.controlGlyphs(isMuted: false)) == Set(trailing.controlGlyphs(isMuted: false)))
        #expect(Set(leading.controlGlyphs(isMuted: true)) == Set(trailing.controlGlyphs(isMuted: true)))
        #expect(leading.controlGlyphs(isMuted: false) == ["xmark", "speaker.wave.2"])
        #expect(trailing.controlGlyphs(isMuted: false) == ["speaker.wave.2", "xmark"])
    }

    @Test func closeStaysNearestTheOuterCornerOnBothEdges() {
        let leading = CompactSidebarGeometry(edge: .leading)
        let trailing = CompactSidebarGeometry(edge: .trailing)

        // Leading: the controls are drawn left to right, so the outer corner is their first control.
        #expect(leading.renderedControls.first == .close)
        // Trailing: drawn right to left, the outer corner is the cluster's last control.
        #expect(trailing.renderedControls.last == .close)
        // Which is the same screen edge: the outer one.
        #expect(leading.controlSide == .leading)
        #expect(trailing.controlSide == .trailing)
    }

    @Test func theOuterCornerAndAlignmentFollowTheEdge() {
        #expect(CompactSidebarGeometry(edge: .leading).edge.outerTopCorner == .topLeading)
        #expect(CompactSidebarGeometry(edge: .trailing).edge.outerTopCorner == .topTrailing)
        #expect(CompactSidebarGeometry(edge: .leading).controlSide.outerAlignment == .leading)
        #expect(CompactSidebarGeometry(edge: .trailing).controlSide.outerAlignment == .trailing)
    }

    @Test func theRowSlotsMirrorFromTheOutsideEdge() {
        // Leading reads outside → inside left to right; trailing reads the same slots right to left.
        #expect(CompactSidebarGeometry(edge: .leading).rowSlots == [.outer, .middle, .inner])
        #expect(CompactSidebarGeometry(edge: .trailing).rowSlots == [.inner, .middle, .outer])
        // The two are each other's reverse: the same row, drawn from the other side.
        #expect(CompactSidebarGeometry(edge: .trailing).rowSlots
                == Array(CompactSidebarGeometry(edge: .leading).rowSlots.reversed()))
    }
}
