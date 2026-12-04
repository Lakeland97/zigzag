import SwiftUI

/// The iPhone/iPad shell: one page, one bar, and tabs and Library where each size class expects them.
///
/// Compact widths keep the Mac's panels behind sheets. Regular widths put tabs and Library in a
/// `NavigationSplitView` sidebar, and the tab overview becomes a grid in the detail column. Both read the same
/// `BrowserModel`; nothing about a tab lives in a view.
struct RootView: View {
    @State private var model = BrowserModel(startURL: URL(string: "https://duckduckgo.com")!)
    @State private var store = LibraryStore.shared
    @FocusState private var addressFocused: Bool
    @State private var showingTabs = false
    @State private var padDestination: PadDestination = .browser
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var isRegular: Bool { sizeClass == .regular }

    var body: some View {
        Group {
            if isRegular {
                regularShell
            } else {
                compactShell
            }
        }
        .tint(ZigzagChrome.tint)
        .continueZigzagActivity(into: model)
        .background(ZigzagChrome.pageGround)
        .background {
            BrowserKeyboardShortcuts(model: model, addressFocused: $addressFocused)
        }
        .sheet(isPresented: $model.showingSettings) {
            SettingsView(model: model)
        }
        .onAppear {
            model.syncAddress()
            recordHistory()
        }
        .onChange(of: model.selectedID) { _, _ in
            if isRegular { padDestination = .browser }
            if addressFocused {
                addressFocused = false
                model.isEditingAddress = false
            }
            model.syncAddress()
            model.isFinding = false
            model.findQuery = ""
        }
        .onChange(of: model.selected?.url) { _, _ in
            model.syncAddress()
            recordHistory()
        }
        .onChange(of: model.selected?.title) { _, _ in
            recordHistory()
        }
        .onChange(of: model.showingLibrary) { _, showing in
            // The lists ask to close the Library; on iPad the Library is a column, so show it as one.
            guard isRegular, showing else { return }
            padDestination = .library(.bookmarks)
            model.showingLibrary = false
        }
    }

    // MARK: - Compact

    private var compactShell: some View {
        VStack(spacing: 0) {
            pageArea
            BrowserBar(model: model,
                       addressFocused: $addressFocused,
                       onTabs: { showingTabs = true },
                       onLibrary: { model.showingLibrary = true },
                       onSettings: { model.showingSettings = true })
        }
        .sheet(isPresented: $showingTabs) {
            TabSwitcherView(model: model)
        }
        .sheet(isPresented: $model.showingLibrary) {
            LibraryView(model: model)
        }
    }

    // MARK: - Regular

    private var regularShell: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            PadSidebarView(model: model,
                           destination: $padDestination,
                           onSettings: { model.showingSettings = true })
        } detail: {
            switch padDestination {
            case .browser:
                browserDetail
            case .tabs:
                PadTabsDetail(model: model, onOpen: openFromOverview)
            case .library(let section):
                PadLibraryDetail(model: model, section: section, onDone: { padDestination = .browser })
            }
        }
        .navigationSplitViewStyle(.balanced)
    }

    private var browserDetail: some View {
        VStack(spacing: 0) {
            pageArea
            BrowserBar(model: model,
                       addressFocused: $addressFocused,
                       onTabs: { padDestination = .tabs },
                       onLibrary: { padDestination = .library(.bookmarks) },
                       onSettings: { model.showingSettings = true })
        }
        .background(ZigzagChrome.pageGround)
    }

    private func openFromOverview(_ tab: Tab) {
        model.select(tab)
        padDestination = .browser
    }

    // MARK: - The page

    @ViewBuilder
    private var pageArea: some View {
        ZStack {
            if let tab = model.selected {
                if tab.url == nil, tab.errorText == nil {
                    NewTabPage(model: model)
                } else {
                    PageSurface(tab: tab)
                        .id(tab.id)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .overlay {
                            if let error = tab.errorText {
                                PageErrorState(message: error,
                                               canGoBack: tab.canGoBack,
                                               onRetry: { tab.reload() },
                                               onBack: { tab.goBack() })
                            }
                        }
                }
            } else {
                NoTabsState(onNewTab: { model.newTab() })
            }
        }
        .overlay(alignment: .top) {
            VStack(spacing: 0) {
                if let tab = model.selected, tab.isLoading, tab.progress > 0, tab.progress < 1 {
                    ProgressView(value: tab.progress)
                        .progressViewStyle(.linear)
                        .tint(ZigzagChrome.tint)
                        .frame(maxWidth: .infinity)
                        .frame(height: 2)
                }
                if model.isFinding, model.selected?.url != nil, model.selected?.errorText == nil {
                    FindBar(model: model)
                }
            }
        }
    }

    private func recordHistory() {
        guard let tab = model.selected, let url = tab.url else { return }
        store.record(title: tab.displayTitle, url: url)
    }
}

#Preview {
    RootView()
}
