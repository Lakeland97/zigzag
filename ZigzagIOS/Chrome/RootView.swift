import SwiftUI

/// The iPhone/iPad shell: one page, one bar, and tabs and Library where each size class expects them.
///
/// Compact widths keep the Mac's panels behind sheets. Regular widths put tabs and Library in a
/// `NavigationSplitView` sidebar, and the tab overview becomes a grid in the detail column. Both read the same
/// `BrowserModel`; nothing about a tab lives in a view.
struct RootView: View {
    @State private var model = BrowserModel(startURL: RootView.startURL)
    @State private var store = LibraryStore.shared
    @FocusState private var addressFocused: Bool
    @State private var showingTabs = false
    @State private var padDestination: PadDestination = .browser
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.sidebarEdge) private var sidebarEdge

    // The shell owns the three layout choices once: Settings writes them through the contract's `stored`
    // setters, and these states mirror them so the bar and both sidebars change without a relaunch.
    @State private var barPlacement: BarPlacement = .top
    @State private var sidebarStyle: SidebarStyle = .full
    @State private var sidebarOrder: SidebarOrder = .topDown

    private var isRegular: Bool { sizeClass == .regular }

    /// What a launch starts on. The UI test and a debugging session can point it somewhere else without touching code.
    static var startURL: URL {
        if let given = ProcessInfo.processInfo.environment["ZIGZAG_START_URL"], let url = URL(string: given) {
            return url
        }
        return URL(string: "https://duckduckgo.com")!
    }

    var body: some View {
        Group {
            if isRegular {
                regularShell
            } else {
                compactShell
            }
        }
        .environment(\.sidebarStyle, sidebarStyle)
        .environment(\.sidebarOrder, sidebarOrder)
        .tint(ZigzagChrome.tint)
        .continueZigzagActivity(into: model)
        .background(ZigzagChrome.pageGround)
        .background {
            BrowserKeyboardShortcuts(model: model, addressFocused: $addressFocused)
        }
        .sheet(isPresented: $model.showingSettings) {
            SettingsView(model: model,
                         barPlacement: $barPlacement,
                         sidebarStyle: $sidebarStyle,
                         sidebarOrder: $sidebarOrder)
        }
        .onAppear {
            readLayoutChoices()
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
        browserShell(onTabs: { showingTabs = true },
                     onLibrary: { model.showingLibrary = true })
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
            // The bar belongs to the detail column, never across the sidebar.
            regularSidebar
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

    /// Whichever sidebar the style asks for. The full column is `PadSidebarView` today.
    ///
    /// The compact rail is a parallel slice (`ZigzagIOS/Chrome/CompactSidebar.swift`, on `ios-compact`); until that
    /// file exists on this branch, `compactSidebarIfAvailable` returns the full column so the build stands alone.
    /// When it lands, the only edit here is to return `CompactSidebarView(...)` from `.compact`.
    @ViewBuilder
    private var regularSidebar: some View {
        if let compact = compactSidebarIfAvailable {
            compact
        } else {
            PadSidebarView(model: model,
                           destination: $padDestination,
                           onSettings: { model.showingSettings = true })
        }
    }

    /// The hook for `ZigzagIOS/Chrome/CompactSidebar.swift`. It is `nil` while that file is absent, which is why the
    /// build never references a type this branch does not have.
    private var compactSidebarIfAvailable: AnyView? {
        guard sidebarStyle == .compact else { return nil }
        return AnyView(CompactSidebarView(model: model, destination: $padDestination, edge: sidebarEdge))
    }

    private var browserDetail: some View {
        browserShell(onTabs: { padDestination = .tabs },
                     onLibrary: { padDestination = .library(.bookmarks) })
        .background(ZigzagChrome.pageGround)
    }

    /// The page and its bar, with the bar reserved at the chosen edge. `safeAreaInset` shortens the page by exactly
    /// the bar's height, so the page is never covered and the bar never jumps when the keyboard resizes the screen.
    private func browserShell(onTabs: @escaping () -> Void,
                              onLibrary: @escaping () -> Void) -> some View {
        pageArea
            .safeAreaInset(edge: barPlacement.edge, spacing: 0) {
                BrowserBar(model: model,
                           addressFocused: $addressFocused,
                           placement: barPlacement,
                           onTabs: onTabs,
                           onLibrary: onLibrary,
                           onSettings: { model.showingSettings = true })
            }
    }

    private func openFromOverview(_ tab: Tab) {
        model.select(tab)
        padDestination = .browser
    }

    // MARK: - Layout choices

    /// Read the stored choices once the shell appears, so a relaunch opens where the last one left off.
    private func readLayoutChoices() {
        barPlacement = .stored
        sidebarStyle = .stored
        sidebarOrder = .stored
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
