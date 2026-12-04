import SwiftUI

/// The Mac's keyboard habits on a hardware keyboard: tabs, address, reload, history and find.
///
/// The buttons are zero-sized and transparent: they exist only to carry a `keyboardShortcut` into the scene, so an
/// iPad with a Magic Keyboard behaves like the browser it is.
struct BrowserKeyboardShortcuts: View {
    @Bindable var model: BrowserModel
    @FocusState.Binding var addressFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            shortcut("t", label: "New Tab") {
                model.newTab()
            }
            shortcut("w", label: "Close Tab") {
                model.closeSelected()
            }
            shortcut("l", label: "Focus Address") {
                model.isFinding = false
                addressFocused = true
            }
            shortcut("r", label: "Reload") {
                model.selected?.reload()
            }
            shortcut("[", label: "Back") {
                model.selected?.goBack()
            }
            shortcut("]", label: "Forward") {
                model.selected?.goForward()
            }
            shortcut("f", label: "Find in Page") {
                addressFocused = false
                model.isFinding = true
            }
            ForEach(1...9, id: \.self) { number in
                shortcut("\(number)", label: "Tab \(number)") {
                    model.selectTab(number: number)
                }
            }
        }
        .frame(width: 1, height: 1)
        .opacity(0)
        .accessibilityHidden(true)
    }

    private func shortcut(_ key: String, label: String, action: @escaping () -> Void) -> some View {
        Button(label, action: action)
            .keyboardShortcut(KeyEquivalent(Character(key)), modifiers: .command)
    }
}
