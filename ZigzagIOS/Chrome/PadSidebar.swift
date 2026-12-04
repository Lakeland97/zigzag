import SwiftUI

/// What the iPad's detail column is showing. The sidebar drives it; the browser and its models stay the same.
enum PadDestination: Hashable {
    case browser
    case tabs
    case library(PadLibrarySection)
}

enum PadLibrarySection: String, CaseIterable, Identifiable, Hashable {
    case bookmarks = "Bookmarks"
    case history = "History"
    case downloads = "Downloads"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .bookmarks: "bookmark"
        case .history: "clock.arrow.circlepath"
        case .downloads: "arrow.down.circle"
        }
    }
}

/// The regular-width sidebar: tabs where the Mac keeps them, Library below, and no sheets to find.
///
/// Under `sidebarStyle == .compact` the same column holds the icon rail instead (`CompactSidebarView`), so switching
/// styles changes what is drawn inside the column rather than the column's width. `NavigationSplitView` places the
/// sidebar on the leading edge, so the compact rail is told `.leading`; a trailing placement would pass `.trailing`.
struct PadSidebarView: View {
    @Bindable var model: BrowserModel
    @Binding var destination: PadDestination
    let onSettings: () -> Void

    @Environment(\.sidebarStyle) private var style

    var body: some View {
        Group {
            switch style {
            case .compact:
                CompactSidebarView(model: model, destination: $destination, edge: .leading)
            case .full:
                fullSidebar
            }
        }
        .navigationTitle("Zigzag")
    }

    private var fullSidebar: some View {
        List {
            Section("Tabs") {
                ForEach(model.tabs) { tab in
                    Button {
                        model.select(tab)
                        destination = .browser
                    } label: {
                        PadTabRow(tab: tab,
                                  selected: destination == .browser && model.selectedID == tab.id)
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(destination == .browser && model.selectedID == tab.id
                                       ? ZigzagChrome.tint.opacity(0.12)
                                       : Color.clear)
                    .swipeActions(edge: .trailing) {
                        Button("Close", role: .destructive) { model.close(tab) }
                    }
                    .contextMenu {
                        Button(role: .destructive) {
                            model.close(tab)
                        } label: {
                            Label("Close Tab", systemImage: "xmark")
                        }
                    }
                }
                .onMove { offsets, newOffset in
                    model.tabs.move(fromOffsets: offsets, toOffset: newOffset)
                }

                Button {
                    model.newTab()
                    destination = .browser
                } label: {
                    PadSidebarRow(title: "New Tab", symbol: "plus")
                }
                .buttonStyle(.plain)

                Button {
                    destination = .tabs
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "rectangle.grid.2x2")
                            .frame(width: 20)
                            .foregroundStyle(ZigzagChrome.tint)
                        Text("All Tabs")
                            .foregroundStyle(.primary)
                        Spacer(minLength: 0)
                        Text("\(model.tabs.count)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .listRowBackground(destination == .tabs ? ZigzagChrome.tint.opacity(0.12) : Color.clear)
            }

            Section("Library") {
                ForEach(PadLibrarySection.allCases) { section in
                    Button {
                        destination = .library(section)
                    } label: {
                        PadSidebarRow(title: section.rawValue, symbol: section.symbol)
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(destination == .library(section)
                                       ? ZigzagChrome.tint.opacity(0.12)
                                       : Color.clear)
                }
            }

            Section {
                Button(action: onSettings) {
                    PadSidebarRow(title: "Settings", symbol: "gearshape")
                }
                .buttonStyle(.plain)
            }
        }
        .listStyle(.sidebar)
        .toolbar {
            EditButton()
        }
    }
}

private struct PadSidebarRow: View {
    let title: String
    let symbol: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .frame(width: 20)
                .foregroundStyle(ZigzagChrome.tint)
            Text(title)
                .foregroundStyle(.primary)
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }
}

private struct PadTabRow: View {
    let tab: Tab
    let selected: Bool

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color(.tertiarySystemFill))
                Image(systemName: "globe")
                    .font(.system(size: 14, weight: .light))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 1) {
                Text(tab.displayTitle)
                    .font(.subheadline.weight(selected ? .semibold : .regular))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(tab.displayHost.isEmpty ? "New Tab" : tab.displayHost)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            if tab.isLoading {
                ProgressView()
                    .controlSize(.mini)
            }
        }
        .contentShape(Rectangle())
    }
}

/// Tabs as a grid in the detail column, the regular-width answer to the phone's tab sheet.
struct PadTabsDetail: View {
    @Bindable var model: BrowserModel
    let onOpen: (Tab) -> Void

    var body: some View {
        NavigationStack {
            TabGrid(model: model, onOpen: onOpen, onNew: {
                onOpen(model.newTab())
            })
            .navigationTitle("Tabs")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        onOpen(model.newTab())
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
        }
    }
}

/// The Library column on iPad: the same three lists the phone shows in its sheet, with a way back to the page.
struct PadLibraryDetail: View {
    @Bindable var model: BrowserModel
    let section: PadLibrarySection
    let onDone: () -> Void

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
            .navigationTitle(section.rawValue)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: onDone)
                }
            }
        }
    }
}
