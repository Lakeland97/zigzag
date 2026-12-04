import CoreGraphics
import Foundation
import Testing
@testable import ZigzagIOS

/// The placement the shell persists, read back through the contract's own `stored` accessor.
@MainActor
struct BarPlacementPersistenceTests {
    @Test func storedRoundTripsAndDefaultsToTop() {
        // The contract reads `UserDefaults.standard`, so the test saves and restores the real key rather than
        // pretending with a separate suite the accessor would never see.
        let defaults = UserDefaults.standard
        let key = "IOS.BarPlacement"
        let previous = defaults.string(forKey: key)
        defer {
            if let previous {
                defaults.set(previous, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }

        defaults.removeObject(forKey: key)
        #expect(BarPlacement.stored == .top)

        BarPlacement.stored = .bottom
        #expect(BarPlacement.stored == .bottom)

        BarPlacement.stored = .top
        #expect(BarPlacement.stored == .top)
    }

    @Test func anUnknownStoredValueFallsBackToTop() {
        let defaults = UserDefaults.standard
        let key = "IOS.BarPlacement"
        let previous = defaults.string(forKey: key)
        defer {
            if let previous {
                defaults.set(previous, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }

        defaults.set("sideways", forKey: key)
        #expect(BarPlacement.stored == .top)
    }
}

/// The bar's frame for each placement given a screen and its safe area, without a running UI.
struct BarGeometryTests {
    private let screen = CGRect(x: 0, y: 0, width: 390, height: 844)
    private let notch = BarInsets(top: 47, leading: 0, bottom: 34, trailing: 0)
    private let height: CGFloat = 110

    @Test func aTopBarSitsAtTheTopSafeEdge() {
        let geometry = BarGeometry(container: screen, safeArea: notch, barHeight: height)
        let bar = geometry.barFrame(for: .top)
        #expect(bar.minY == 47)
        #expect(bar.height == height)
        #expect(bar.width == 390)
    }

    @Test func aBottomBarSitsAboveTheHomeIndicator() {
        let geometry = BarGeometry(container: screen, safeArea: notch, barHeight: height)
        let bar = geometry.barFrame(for: .bottom)
        // Ends exactly at the bottom safe edge (844 - 34), never under the home indicator.
        let bottomSafeEdge: CGFloat = 844 - 34
        #expect(bar.maxY == bottomSafeEdge, "got \(String(format: "%.17g", bar.maxY)) want \(String(format: "%.17g", bottomSafeEdge))")
        #expect(bar.height == height)
        #expect(bar.width == 390)
    }

    @Test func thePageTakesWhatTheBarLeavesAndNeverOverlapsIt() {
        let geometry = BarGeometry(container: screen, safeArea: notch, barHeight: height)

        for placement in BarPlacement.allCases {
            let bar = geometry.barFrame(for: placement)
            let page = geometry.pageFrame(for: placement)
            #expect(bar.maxY == page.minY || bar.minY == page.maxY, "\(placement) bar and page must meet, not overlap")
            #expect(page.height == geometry.contentHeight - height)
            #expect(page.height + bar.height == geometry.contentHeight)
        }
    }

    @Test func thePageInsetMatchesTheBarHeightOnTheBarsEdge() {
        let geometry = BarGeometry(container: screen, safeArea: notch, barHeight: height)

        #expect(geometry.pageInsets(for: .top) == BarInsets(top: height))
        #expect(geometry.pageInsets(for: .bottom) == BarInsets(bottom: height))
    }

    @Test func landscapeKeepsTheBarInsideTheSafeArea() {
        let rotated = CGRect(x: 0, y: 0, width: 844, height: 390)
        let landscapeSafe = BarInsets(top: 0, leading: 47, bottom: 21, trailing: 47)
        let geometry = BarGeometry(container: rotated, safeArea: landscapeSafe, barHeight: height)

        let bottom = geometry.barFrame(for: .bottom)
        let expectedBottom: CGFloat = 390 - 21
        #expect(bottom.maxY == expectedBottom)
        #expect(bottom.minX == 0)
        #expect(bottom.width == 844, "the bar spans the safe width, not the notch-inset width")

        let top = geometry.barFrame(for: .top)
        #expect(top.minY == 0)
        #expect(top.minX == 0)
    }

    @Test func aTallerBarShortensThePageByTheSameAmount() {
        // The editing row makes the bar taller; the page must give up exactly the difference.
        let shorter = BarGeometry(container: screen, safeArea: notch, barHeight: 90)
        let taller = BarGeometry(container: screen, safeArea: notch, barHeight: 150)
        #expect(shorter.pageFrame(for: .bottom).height - taller.pageFrame(for: .bottom).height == 60)
    }
}
