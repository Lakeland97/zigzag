import SwiftUI

/// The shell's small design vocabulary: Zigzag's navy accent, a flat icon button, and a quiet page ground.
///
/// The Mac's `Design/` is an AppKit control library and does not port. What does port is the restraint: one accent,
/// system type, and no movement except what the person's own finger causes.
enum ZigzagChrome {
    /// Zigzag's brand blue, from the Mac's `Brand.navyHue`, made legible in both appearances.
    static let tint = Color(uiColor: UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0.60, green: 0.78, blue: 0.94, alpha: 1)
        }
        return UIColor(red: 0.08, green: 0.31, blue: 0.50, alpha: 1)
    })

    static let pageGround = Color(uiColor: .systemBackground)
    static let quietGround = Color(uiColor: .secondarySystemBackground)
    static let hairline = Color(uiColor: .separator)
}

/// An icon-sized button that dims under the finger and never bounces, the same weight as a Mac toolbar button.
struct ChromeIconButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(minWidth: 36, minHeight: 36)
            .contentShape(Rectangle())
            .opacity(isEnabled ? (configuration.isPressed ? 0.5 : 1) : 0.3)
    }
}

/// A small monogram or symbol tile, used where a snapshot would be noise.
struct ChromeGlyphTile: View {
    let symbol: String
    var size: CGFloat = 34

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(ZigzagChrome.tint.opacity(0.10))
            Image(systemName: symbol)
                .font(.system(size: size * 0.44, weight: .regular))
                .foregroundStyle(ZigzagChrome.tint)
        }
        .frame(width: size, height: size)
    }
}
