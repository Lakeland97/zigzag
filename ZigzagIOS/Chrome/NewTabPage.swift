import SwiftUI

/// The start page: Zigzag's name, one search field, the bookmarks that are kept, and the last places visited.
///
/// The Mac puts favorites under the address and recents in the sidebar. On a phone the blank tab is where both meet.
struct NewTabPage: View {
    @Bindable var model: BrowserModel
    @State private var store = LibraryStore.shared
    @State private var query = ""
    @FocusState private var searchFocused: Bool

    private let favoriteColumns = [GridItem(.adaptive(minimum: 96, maximum: 140), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header
                searchField
                favorites
                if !store.history.isEmpty {
                    continueSection
                }
            }
            .frame(maxWidth: 720, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.vertical, 28)
            .frame(maxWidth: .infinity)
        }
        .background(ZigzagChrome.pageGround)
        .scrollDismissesKeyboard(.interactively)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Zigzag")
                .font(.largeTitle.weight(.semibold))
                .tracking(-0.8)
            Text("A calm place to start.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search or enter address", text: $query)
                .textFieldStyle(.plain)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.webSearch)
                .submitLabel(.go)
                .focused($searchFocused)
                .onSubmit(openTypedText)
            if !query.isEmpty {
                Button {
                    query = ""
                    searchFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear Search")
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 46)
        .background(ZigzagChrome.quietGround, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(searchFocused ? ZigzagChrome.tint.opacity(0.55) : .clear, lineWidth: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .simultaneousGesture(TapGesture().onEnded { searchFocused = true })
    }

    @ViewBuilder
    private var favorites: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Favorites")
                .font(.headline)

            if store.bookmarks.isEmpty {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "bookmark")
                        .foregroundStyle(ZigzagChrome.tint)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("No favorites yet")
                            .font(.subheadline.weight(.medium))
                        Text("Bookmark a page and it will wait here.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(ZigzagChrome.quietGround, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                LazyVGrid(columns: favoriteColumns, alignment: .leading, spacing: 12) {
                    ForEach(store.bookmarks) { bookmark in
                        favoriteTile(bookmark)
                    }
                }
            }
        }
    }

    private func favoriteTile(_ bookmark: Bookmark) -> some View {
        Button {
            open(bookmark.url)
        } label: {
            VStack(spacing: 8) {
                ChromeGlyphTile(symbol: bookmark.symbol ?? "globe", size: 46)
                VStack(spacing: 1) {
                    Text(bookmark.title)
                        .font(.caption)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(bookmark.url.host()?.withoutWWW ?? "")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .padding(.horizontal, 8)
            .background(ZigzagChrome.quietGround, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(bookmark.title), \(bookmark.url.host() ?? bookmark.url.absoluteString)")
    }

    private var continueSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Continue where you left off")
                .font(.headline)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(store.history.prefix(8))) { visit in
                        Button {
                            open(visit.url)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Image(systemName: "clock")
                                    .font(.caption)
                                    .foregroundStyle(ZigzagChrome.tint)
                                Text(visit.title)
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text(visit.url.host()?.withoutWWW ?? "")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            .frame(width: 188, alignment: .leading)
                            .padding(12)
                            .background(ZigzagChrome.quietGround, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(visit.title), \(visit.url.host() ?? visit.url.absoluteString)")
                    }
                }
                .padding(.horizontal, 1)
            }
        }
    }

    private func openTypedText() {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, model.selected != nil else { return }
        model.addressText = text
        model.submitAddress()
        query = ""
        searchFocused = false
    }

    private func open(_ url: URL) {
        model.selected?.load(url)
    }
}
