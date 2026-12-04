import SwiftUI

/// The bookmarks list: what the Mac's sidebar and bookmarks bar show, as one list.
struct BookmarkList: View {
    @Bindable var model: BrowserModel
    @State private var store = LibraryStore.shared
    @State private var isAdding = false
    @State private var newTitle = ""
    @State private var newAddress = ""

    var body: some View {
        List {
            if store.bookmarks.isEmpty {
                ContentUnavailableView("No Bookmarks", systemImage: "bookmark",
                                       description: Text("Bookmark a page from its menu."))
            }
            ForEach(store.bookmarks) { bookmark in
                Button {
                    model.newTab(url: bookmark.url)
                    model.showingLibrary = false
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(bookmark.title).foregroundStyle(.primary)
                        Text(bookmark.url.absoluteString)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .swipeActions {
                    Button("Delete", role: .destructive) { store.removeBookmark(bookmark) }
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { isAdding = true } label: { Image(systemName: "plus") }
            }
        }
        .alert("New Bookmark", isPresented: $isAdding) {
            TextField("Title", text: $newTitle)
            TextField("Address", text: $newAddress)
                .textInputAutocapitalization(.never)
                .keyboardType(.URL)
            Button("Cancel", role: .cancel) {}
            Button("Add") {
                if let url = URL(string: newAddress) {
                    store.addBookmark(title: newTitle, url: url)
                }
                newTitle = ""; newAddress = ""
            }
        }
    }
}

/// The history list: newest first, searchable, clearing behind a confirmation.
struct HistoryList: View {
    @Bindable var model: BrowserModel
    @State private var store = LibraryStore.shared
    @State private var query = ""
    @State private var confirmingClear = false

    private var results: [Visit] {
        guard !query.isEmpty else { return store.history }
        return store.history.filter {
            $0.title.localizedCaseInsensitiveContains(query) || $0.url.absoluteString.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        List {
            ForEach(results) { visit in
                Button {
                    model.newTab(url: visit.url)
                    model.showingLibrary = false
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(visit.title).foregroundStyle(.primary)
                        Text(visit.url.host() ?? visit.url.absoluteString)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .swipeActions {
                    Button("Delete", role: .destructive) { store.removeVisit(visit) }
                }
            }
        }
        .searchable(text: $query, prompt: "Search History")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Clear", role: .destructive) { confirmingClear = true }
                    .disabled(store.history.isEmpty)
            }
        }
        .confirmationDialog("Clear All History?", isPresented: $confirmingClear, titleVisibility: .visible) {
            Button("Clear History", role: .destructive) { store.clearHistory() }
        }
    }
}

/// Downloads: the panel's rows, with progress while they come and a share sheet once they're here.
struct DownloadsList: View {
    @State private var downloads = DownloadsModel.shared

    var body: some View {
        List {
            if downloads.items.isEmpty {
                ContentUnavailableView("No Downloads", systemImage: "arrow.down.circle",
                                       description: Text("Files you download are kept in Files, under Zigzag."))
            }
            ForEach(downloads.items) { item in
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.filename).lineLimit(1)
                    switch item.state {
                    case .downloading:
                        ProgressView(value: item.progress)
                    case .finished:
                        if let file = downloads.file(for: item) {
                            ShareLink(item: file) { Label("Share", systemImage: "square.and.arrow.up") }
                                .font(.caption)
                        } else {
                            Text("Moved or deleted").font(.caption).foregroundStyle(.secondary)
                        }
                    case .failed:
                        Text(item.failure ?? "Didn't finish").font(.caption).foregroundStyle(.red)
                    case .cancelled:
                        Text("Canceled").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .swipeActions {
                    Button("Delete", role: .destructive) { downloads.remove(item.id) }
                }
            }
        }
    }
}
