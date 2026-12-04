import SwiftUI

/// The thumb-side bar: navigation and the address while browsing, then the page's own actions underneath.
///
/// While the field is being edited the actions step aside and the suggestions take their room. Share, bookmark and
/// find are the page's; Library, tabs and Settings belong to the shell.
struct BrowserBar: View {
    @Bindable var model: BrowserModel
    @FocusState.Binding var addressFocused: Bool
    @State private var store = LibraryStore.shared

    /// Which screen edge the shell pinned the bar to. Only the hairline moves: it belongs on the side facing the page.
    var placement: BarPlacement = .top

    let onTabs: () -> Void
    let onLibrary: () -> Void
    let onSettings: () -> Void

    private var tab: Tab? { model.selected }
    private var pageURL: URL? { tab?.url }
    private var isBookmarked: Bool { pageURL.map(store.isBookmarked) ?? false }

    var body: some View {
        VStack(spacing: 2) {
            if addressFocused {
                editingRow
            } else {
                browsingRows
            }
        }
        .padding(.vertical, 5)
        .background(.bar)
        .overlay(alignment: placement == .bottom ? .top : .bottom) {
            Divider()
        }
    }

    private var editingRow: some View {
        HStack(alignment: .bottom, spacing: 8) {
            AddressBar(model: model, focused: $addressFocused)
            Button("Cancel", action: cancelEditing)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(ZigzagChrome.tint)
                .padding(.bottom, 8)
                .padding(.trailing, 4)
        }
        .padding(.horizontal, 10)
    }

    private var browsingRows: some View {
        VStack(spacing: 1) {
            HStack(spacing: 3) {
                barButton("chevron.backward", label: "Back") {
                    tab?.goBack()
                }
                .disabled(tab?.canGoBack != true)

                barButton("chevron.forward", label: "Forward") {
                    tab?.goForward()
                }
                .disabled(tab?.canGoForward != true)

                AddressBar(model: model, focused: $addressFocused)

                barButton(tab?.isLoading == true ? "xmark" : "arrow.clockwise",
                          label: tab?.isLoading == true ? "Stop" : "Reload") {
                    if tab?.isLoading == true {
                        tab?.stop()
                    } else {
                        tab?.reload()
                    }
                }
                .disabled(tab == nil)
            }
            .padding(.horizontal, 6)

            HStack(spacing: 2) {
                barButton(isBookmarked ? "bookmark.fill" : "bookmark",
                          label: isBookmarked ? "Remove Bookmark" : "Add Bookmark") {
                    guard let tab, let url = tab.url else { return }
                    store.toggleBookmark(title: tab.displayTitle, url: url)
                }
                .foregroundStyle(isBookmarked ? ZigzagChrome.tint : Color.primary)
                .disabled(pageURL == nil)

                if let tab {
                    PictureInPictureButton(tab: tab)
                }

                shareButton

                barButton("magnifyingglass", label: "Find in Page") {
                    addressFocused = false
                    model.isFinding.toggle()
                }
                .disabled(pageURL == nil)

                Spacer(minLength: 0)

                barButton("book", label: "Library", action: onLibrary)

                tabCountButton

                barButton("gearshape", label: "Settings", action: onSettings)
            }
            .padding(.horizontal, 10)
        }
    }

    @ViewBuilder
    private var shareButton: some View {
        if let url = pageURL {
            ShareLink(item: url) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 17, weight: .regular))
            }
            .buttonStyle(ChromeIconButtonStyle())
            .accessibilityLabel("Share")
        } else {
            barButton("square.and.arrow.up", label: "Share") {}
                .disabled(true)
        }
    }

    private var tabCountButton: some View {
        Button(action: onTabs) {
            HStack(spacing: 3) {
                Image(systemName: "square.on.square")
                    .font(.system(size: 16, weight: .regular))
                Text("\(model.tabs.count)")
                    .font(.caption2.weight(.semibold))
                    .monospacedDigit()
            }
            .frame(minWidth: 38, minHeight: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(ChromeIconButtonStyle())
        .accessibilityLabel("Tabs, \(model.tabs.count) open")
    }

    private func barButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .regular))
                .frame(minWidth: 36, minHeight: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(ChromeIconButtonStyle())
        .accessibilityLabel(label)
    }

    private func cancelEditing() {
        model.isEditingAddress = false
        model.syncAddress()
        addressFocused = false
    }
}
