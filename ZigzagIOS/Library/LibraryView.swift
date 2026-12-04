import SwiftUI

/// Bookmarks, history and downloads in one sheet, the way Mobile Safari puts them behind one button.
///
/// What the Mac app spreads across a sidebar, the bookmarks bar, a downloads panel and a history menu lands here as
/// three lists in a segmented control.
struct LibraryView: View {
    @Bindable var model: BrowserModel
    @Environment(\.dismiss) private var dismiss
    @State private var section: Section = .bookmarks

    enum Section: String, CaseIterable, Identifiable {
        case bookmarks = "Bookmarks"
        case history = "History"
        case downloads = "Downloads"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            Group {
                switch section {
                case .bookmarks:
                    BookmarkList(model: model)
                case .history:
                    HistoryList(model: model)
                case .downloads:
                    DownloadsList()
                }
            }
            .navigationTitle("Library")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("Section", selection: $section) {
                        ForEach(Section.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
