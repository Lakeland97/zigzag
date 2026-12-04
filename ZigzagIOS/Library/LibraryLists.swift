import QuickLook
import SwiftUI
import UniformTypeIdentifiers
import UIKit

// MARK: - Bookmarks

/// Bookmarks with one level of folders: All, Unfiled, or a folder. A bookmark's menu moves it; the folder menu
/// renames or deletes one, and the plus menu adds pages, folders and imported files.
struct BookmarkList: View {
    @Bindable var model: BrowserModel
    @State private var store = LibraryStore.shared

    @State private var selection: FolderSelection = .all
    @State private var isAddingBookmark = false
    @State private var newTitle = ""
    @State private var newAddress = ""
    @State private var isAddingFolder = false
    @State private var newFolderName = ""
    @State private var folderToRename: BookmarkFolder?
    @State private var renameText = ""
    @State private var folderToDelete: BookmarkFolder?
    @State private var showingImporter = false
    @State private var showingExporter = false
    @State private var exportDocument: BookmarksHTMLDocument?
    @State private var notice: LibraryNotice?

    private enum FolderSelection: Hashable {
        case all
        case unfiled
        case folder(UUID)
    }

    private var displayedBookmarks: [Bookmark] {
        switch selection {
        case .all: store.bookmarks
        case .unfiled: store.bookmarks(in: nil)
        case .folder(let id): store.bookmarks(in: id)
        }
    }

    private var selectionTitle: String {
        switch selection {
        case .all: String(localized: "All Bookmarks", comment: "Bookmark folder filter showing every bookmark.")
        case .unfiled: String(localized: "Unfiled", comment: "Bookmark folder filter showing bookmarks in no folder.")
        case .folder(let id): store.folder(id)?.name ?? String(localized: "Folder", comment: "A bookmark folder with no readable name.")
        }
    }

    private var selectionImage: String {
        switch selection {
        case .all: "bookmark"
        case .unfiled: "tray"
        case .folder: "folder"
        }
    }

    private var emptyDescription: String {
        switch selection {
        case .all: String(localized: "Bookmark a page from its menu.", comment: "Empty bookmarks list.")
        case .unfiled: String(localized: "Bookmarks moved out of a folder appear here.", comment: "Empty unfiled bookmarks list.")
        case .folder: String(localized: "This folder is empty. Move a bookmark here from its menu.", comment: "Empty bookmark folder.")
        }
    }

    private var addFolderID: UUID? {
        if case .folder(let id) = selection { return id }
        return nil
    }

    var body: some View {
        List {
            Section {
                Menu {
                    folderMenu
                } label: {
                    HStack {
                        Label(selectionTitle, systemImage: selectionImage)
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("\(displayedBookmarks.count)")
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Show Bookmarks In")
            }

            if displayedBookmarks.isEmpty {
                ContentUnavailableView("No Bookmarks", systemImage: "bookmark", description: Text(emptyDescription))
            } else {
                Section {
                    ForEach(displayedBookmarks) { bookmark in
                        bookmarkRow(bookmark)
                    }
                } header: {
                    Text("Bookmarks")
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    addMenu
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Add Bookmark or Folder")
            }
        }
        .alert("New Bookmark", isPresented: $isAddingBookmark) {
            TextField("Title", text: $newTitle)
            TextField("Address", text: $newAddress)
                .textInputAutocapitalization(.never)
                .keyboardType(.URL)
            Button("Cancel", role: .cancel) {}
            Button("Add") { addBookmark() }
        } message: {
            Text("It will be saved in \(selectionTitle).")
        }
        .alert("New Folder", isPresented: $isAddingFolder) {
            TextField("Name", text: $newFolderName)
            Button("Cancel", role: .cancel) {}
            Button("Create") {
                if let folder = store.addFolder(named: newFolderName) {
                    selection = .folder(folder.id)
                }
                newFolderName = ""
            }
        }
        .alert("Rename Folder", isPresented: Binding(
            get: { folderToRename != nil },
            set: { if !$0 { folderToRename = nil } }
        )) {
            TextField("Name", text: $renameText)
            Button("Cancel", role: .cancel) { folderToRename = nil }
            Button("Save") {
                if let folder = folderToRename { store.renameFolder(folder, to: renameText) }
                folderToRename = nil
            }
        }
        .confirmationDialog("Delete Folder?", isPresented: Binding(
            get: { folderToDelete != nil },
            set: { if !$0 { folderToDelete = nil } }
        ), titleVisibility: .visible) {
            Button("Delete Folder", role: .destructive) {
                if let folder = folderToDelete {
                    store.deleteFolder(folder)
                    if case .folder(let id) = selection, id == folder.id { selection = .all }
                }
                folderToDelete = nil
            }
            Button("Cancel", role: .cancel) { folderToDelete = nil }
        } message: {
            if let folder = folderToDelete {
                Text("“\(folder.name)” is removed; its bookmarks stay in All Bookmarks.")
            }
        }
        .alert(item: $notice) { notice in
            Alert(title: Text(notice.title), message: Text(notice.message), dismissButton: .default(Text("OK")))
        }
        .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.html], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first { importBookmarks(from: url) }
            case .failure(let error):
                notice = LibraryNotice(title: String(localized: "Couldn't Import"), message: error.localizedDescription)
            }
        }
        .fileExporter(isPresented: $showingExporter, document: exportDocument, contentType: .html,
                      defaultFilename: "Zigzag Bookmarks") { result in
            exportDocument = nil
            if case .failure(let error) = result {
                notice = LibraryNotice(title: String(localized: "Couldn't Export"), message: error.localizedDescription)
            }
        }
    }

    // MARK: Menus

    @ViewBuilder
    private var folderMenu: some View {
        Picker("Folder", selection: $selection) {
            Text("All Bookmarks (\(store.bookmarks.count))").tag(FolderSelection.all)
            Text("Unfiled (\(store.bookmarks(in: nil).count))").tag(FolderSelection.unfiled)
            ForEach(store.folders) { folder in
                Text("\(folder.name) (\(store.bookmarks(in: folder.id).count))")
                    .tag(FolderSelection.folder(folder.id))
            }
        }
        Divider()
        if case .folder(let id) = selection, let folder = store.folder(id) {
            Button {
                renameText = folder.name
                folderToRename = folder
            } label: {
                Label("Rename Folder…", systemImage: "pencil")
            }
            Button(role: .destructive) {
                folderToDelete = folder
            } label: {
                Label("Delete Folder", systemImage: "trash")
            }
            Divider()
        }
        Button {
            newFolderName = ""
            isAddingFolder = true
        } label: {
            Label("New Folder…", systemImage: "folder.badge.plus")
        }
    }

    @ViewBuilder
    private var addMenu: some View {
        Button {
            newTitle = ""
            newAddress = ""
            isAddingBookmark = true
        } label: {
            Label("New Bookmark", systemImage: "bookmark")
        }
        Button {
            newFolderName = ""
            isAddingFolder = true
        } label: {
            Label("New Folder…", systemImage: "folder.badge.plus")
        }
        Divider()
        Button {
            showingImporter = true
        } label: {
            Label("Import Bookmarks…", systemImage: "square.and.arrow.down")
        }
        Button {
            exportDocument = BookmarksHTMLDocument(html: store.bookmarksHTML())
            showingExporter = true
        } label: {
            Label("Export Bookmarks…", systemImage: "square.and.arrow.up")
        }
    }

    // MARK: Rows

    @ViewBuilder
    private func bookmarkRow(_ bookmark: Bookmark) -> some View {
        HStack(spacing: 8) {
            Button {
                model.newTab(url: bookmark.url)
                model.showingLibrary = false
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(bookmark.title)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(subtitle(for: bookmark))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Menu {
                Section("Move to") {
                    Button {
                        store.moveBookmark(bookmark, to: nil)
                    } label: {
                        Label("Top Level", systemImage: bookmark.folderID == nil ? "checkmark" : "tray")
                    }
                    ForEach(store.folders) { folder in
                        Button {
                            store.moveBookmark(bookmark, to: folder.id)
                        } label: {
                            Label(folder.name, systemImage: bookmark.folderID == folder.id ? "checkmark" : "folder")
                        }
                    }
                }
                Divider()
                Button(role: .destructive) {
                    store.removeBookmark(bookmark)
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Bookmark Actions")
        }
        .swipeActions {
            Button("Delete", role: .destructive) { store.removeBookmark(bookmark) }
        }
    }

    private func subtitle(for bookmark: Bookmark) -> String {
        let address = bookmark.url.absoluteString
        guard case .all = selection, let folder = store.folder(bookmark.folderID) else { return address }
        return "\(folder.name) · \(address)"
    }

    // MARK: Actions

    private func addBookmark() {
        let address = newAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        switch AddressEntry.parse(address, engine: model.searchEngine) {
        case .url(let url):
            store.addBookmark(title: newTitle, url: url, folderID: addFolderID)
        case .search(let query):
            if let url = model.searchEngine.searchURL(for: query) {
                store.addBookmark(title: newTitle, url: url, folderID: addFolderID)
            }
        case .empty:
            break
        }
        newTitle = ""
        newAddress = ""
    }

    private func importBookmarks(from url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let parsed = BookmarkHTML.parse(data)
            guard !parsed.bookmarks.isEmpty else {
                notice = LibraryNotice(
                    title: String(localized: "No Bookmarks Found"),
                    message: String(localized: "That file has no bookmarks Zigzag can read. Export your bookmarks as an HTML file from a browser, then try again.")
                )
                return
            }
            let summary = store.importBookmarks(parsed)
            notice = LibraryNotice(title: String(localized: "Bookmarks Imported"), message: summary.message)
        } catch {
            notice = LibraryNotice(title: String(localized: "Couldn't Import"), message: error.localizedDescription)
        }
    }
}

// MARK: - History

/// History grouped by day, newest first, with search across titles and addresses.
struct HistoryList: View {
    @Bindable var model: BrowserModel
    @State private var store = LibraryStore.shared
    @State private var query = ""
    @State private var confirmingClear = false

    private var days: [HistoryDay] {
        store.historyDays(matching: query)
    }

    var body: some View {
        List {
            if days.isEmpty {
                if query.isEmpty {
                    ContentUnavailableView("No History", systemImage: "clock",
                                           description: Text("Pages you visit appear here."))
                } else {
                    ContentUnavailableView("No Results", systemImage: "magnifyingglass",
                                           description: Text("No history matches “\(query)”."))
                }
            } else {
                ForEach(days) { day in
                    Section {
                        ForEach(day.visits) { visit in
                            historyRow(visit)
                        }
                    } header: {
                        HStack {
                            Text(HistoryDateLabel.title(for: day.date))
                            Spacer()
                            Text("\(day.visits.count)")
                        }
                        .textCase(nil)
                    }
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

    @ViewBuilder
    private func historyRow(_ visit: Visit) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Button {
                model.newTab(url: visit.url)
                model.showingLibrary = false
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(visit.title)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(visit.url.host() ?? visit.url.absoluteString)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Text(visit.visited.formatted(date: .omitted, time: .shortened))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .swipeActions {
            Button("Delete", role: .destructive) { store.removeVisit(visit) }
        }
    }
}

// MARK: - Downloads

/// Downloads: progress while they come, then Open, Share, Save to Files and Delete. A failed row says why; a file
/// that has gone since says so, as the Mac panel does.
struct DownloadsList: View {
    @State private var downloads = DownloadsModel.shared
    @State private var previewURL: URL?
    @State private var exportRequest: ExportRequest?
    @State private var retrying: Set<UUID> = []

    private struct ExportRequest: Identifiable {
        let id = UUID()
        let url: URL
    }

    var body: some View {
        List {
            if downloads.items.isEmpty {
                ContentUnavailableView("No Downloads", systemImage: "arrow.down.circle",
                                       description: Text("Files you download are kept in Files, under Zigzag."))
            } else {
                Section {
                    ForEach(downloads.items) { item in
                        downloadRow(item)
                    }
                } header: {
                    HStack {
                        Text("Downloads")
                        Spacer()
                        Text("\(downloads.items.count)")
                    }
                    .textCase(nil)
                }
            }
        }
        .quickLookPreview($previewURL)
        .sheet(item: $exportRequest) { request in
            DocumentExporter(url: request.url, isPresented: Binding(
                get: { exportRequest != nil },
                set: { if !$0 { exportRequest = nil } }
            ))
        }
    }

    @ViewBuilder
    private func downloadRow(_ item: DownloadsModel.Item) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text(item.filename).lineLimit(1)
                switch item.state {
                case .downloading:
                    if retrying.contains(item.id) {
                        ProgressView()
                    } else {
                        ProgressView(value: item.progress)
                    }
                case .finished:
                    if downloads.file(for: item) == nil {
                        Text("Moved or deleted")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                case .failed:
                    Text(item.failure ?? String(localized: "Didn't finish", comment: "A download that failed without a reason."))
                        .font(.caption)
                        .foregroundStyle(.red)
                    if isWeb(item.sourceURL) {
                        Button("Retry") { retry(item) }
                            .font(.caption)
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                    }
                case .cancelled:
                    Text("Canceled")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let file = downloads.file(for: item) {
                Menu {
                    Button {
                        previewURL = file
                    } label: {
                        Label("Open", systemImage: "doc.text.magnifyingglass")
                    }
                    ShareLink(item: file) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        exportRequest = ExportRequest(url: file)
                    } label: {
                        Label("Save to Files", systemImage: "folder")
                    }
                    Divider()
                    Button(role: .destructive) {
                        delete(item)
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Download Actions")
            }
        }
        .swipeActions {
            Button("Delete", role: .destructive) { delete(item) }
        }
    }

    private func isWeb(_ url: URL?) -> Bool {
        guard let scheme = url?.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }

    private func delete(_ item: DownloadsModel.Item) {
        if item.state == .downloading { downloads.cancel(item.id) }
        if let file = item.fileURL { try? FileManager.default.removeItem(at: file) }
        downloads.remove(item.id)
    }

    @MainActor
    private func retry(_ item: DownloadsModel.Item) {
        guard let source = item.sourceURL, isWeb(source) else { return }
        let filename = item.filename
        downloads.remove(item.id)
        let id = downloads.begin(filename: filename, sourceURL: source)
        retrying.insert(id)

        Task { @MainActor in
            defer { retrying.remove(id) }
            do {
                let (temporary, response) = try await URLSession.shared.download(from: source)
                if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                    try? FileManager.default.removeItem(at: temporary)
                    throw NSError(
                        domain: NSURLErrorDomain,
                        code: URLError.badServerResponse.rawValue,
                        userInfo: [NSLocalizedDescriptionKey: "The server answered \(http.statusCode)."]
                    )
                }
                let suggested = response.suggestedFilename ?? filename
                let name = (suggested as NSString).lastPathComponent
                let destination = DownloadsModel.uniqueDestination(for: name.isEmpty ? "Download" : name,
                                                                   in: DownloadsModel.ensureFolder())
                try FileManager.default.moveItem(at: temporary, to: destination)
                downloads.finish(id, at: destination)
            } catch {
                downloads.fail(id, reason: error.localizedDescription)
            }
        }
    }
}

/// A `UIDocumentPickerViewController` in a sheet, for copying a finished download into Files or iCloud Drive.
private struct DocumentExporter: UIViewControllerRepresentable {
    let url: URL
    @Binding var isPresented: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forExporting: [url], asCopy: true)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let parent: DocumentExporter

        init(_ parent: DocumentExporter) {
            self.parent = parent
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            parent.isPresented = false
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            parent.isPresented = false
        }
    }
}

private struct LibraryNotice: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}
