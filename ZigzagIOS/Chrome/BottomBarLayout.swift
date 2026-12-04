import CoreGraphics

/// Four screen edges as plain numbers, so the geometry below stays independent of any UI framework.
struct BarInsets: Equatable {
    var top: CGFloat = 0
    var leading: CGFloat = 0
    var bottom: CGFloat = 0
    var trailing: CGFloat = 0
}

/// Where the bar and the page land for a placement, given the screen's safe area.
///
/// The shell expresses this rule with `safeAreaInset`, which reserves the bar's height at whichever edge it sits on
/// and shortens the page by exactly that much; nothing overlaps. This type is the same rule in numbers, so the
/// tests can pin it without a running UI.
///
/// For both placements the bar spans the container's safe width, the page keeps the remaining height, and the page's
/// inset on the bar's edge equals the bar's height:
///
/// - `.top`: the bar starts at the top safe edge, the page below it.
/// - `.bottom`: the bar ends at the bottom safe edge — above the home indicator — and the page above it.
struct BarGeometry: Equatable {
    /// The whole screen, in its own coordinate space.
    var container: CGRect
    /// The status bar, notch and home indicator: space the bar must stay inside.
    var safeArea: BarInsets
    /// The bar's height as laid out; it changes with the editing row, so the page inset follows it.
    var barHeight: CGFloat

    var contentWidth: CGFloat {
        max(0, container.width - safeArea.leading - safeArea.trailing)
    }

    var contentHeight: CGFloat {
        max(0, container.height - safeArea.top - safeArea.bottom)
    }

    /// The bar spans the screen's safe width. On a landscape phone the horizontal safe insets are the notch's ears:
    /// the status bar and home indicator belong to the vertical edges, so the bar runs edge to edge beside them.
    /// Taking the safe width for a nav bar is right on the side a sidebar occupies and wrong at the top or bottom,
    /// where the system already keeps the bar's own content out of the ears.
    func barFrame(for placement: BarPlacement) -> CGRect {
        let x = container.minX
        let width = max(0, container.width)
        switch placement {
        case .top:
            return CGRect(x: x,
                          y: container.minY + safeArea.top,
                          width: width,
                          height: barHeight)
        case .bottom:
            return CGRect(x: x,
                          y: container.maxY - safeArea.bottom - barHeight,
                          width: width,
                          height: barHeight)
        }
    }

    func pageFrame(for placement: BarPlacement) -> CGRect {
        let x = container.minX + safeArea.leading
        // The page, unlike the bar, does stay out of the ears: its content is not chrome the system insets.
        let height = max(0, contentHeight - barHeight)
        switch placement {
        case .top:
            return CGRect(x: x,
                          y: container.minY + safeArea.top + barHeight,
                          width: contentWidth,
                          height: height)
        case .bottom:
            return CGRect(x: x,
                          y: container.minY + safeArea.top,
                          width: contentWidth,
                          height: height)
        }
    }

    /// What the page must stay clear of on the bar's edge. The other three sides are the screen's own safe area.
    func pageInsets(for placement: BarPlacement) -> BarInsets {
        switch placement {
        case .top:
            return BarInsets(top: barHeight)
        case .bottom:
            return BarInsets(bottom: barHeight)
        }
    }
}
