import SwiftUI

// MARK: - Model helpers the chrome needs

extension BrowserModel {
    /// Put a dragged tab where another tab is. Dropping onto a neighbour lands on its near side.
    func moveTab(_ id: Tab.ID, before target: Tab.ID) {
        guard id != target,
              let from = tabs.firstIndex(where: { $0.id == id }),
              let to = tabs.firstIndex(where: { $0.id == target }) else { return }
        let moved = tabs.remove(at: from)
        let destination = from < to ? to - 1 : to
        tabs.insert(moved, at: destination)
    }

    /// Nudge a tab one place left or right, for the grid's context menu.
    func moveTab(_ id: Tab.ID, by offset: Int) {
        guard let from = tabs.firstIndex(where: { $0.id == id }) else { return }
        let to = from + offset
        guard tabs.indices.contains(to) else { return }
        let moved = tabs.remove(at: from)
        tabs.insert(moved, at: to)
    }

    /// ⌘1…⌘8 choose the tab in that place; ⌘9 is the last, as browsers have always treated it.
    func selectTab(number: Int) {
        guard number > 0, !tabs.isEmpty else { return }
        if number == 9 {
            select(tabs[tabs.count - 1])
        } else if tabs.indices.contains(number - 1) {
            select(tabs[number - 1])
        }
    }

    func closeSelected() {
        guard let selected else { return }
        close(selected)
    }
}

// MARK: - The sheet

/// Tabs behind one button. iPhone gets a list that can be put into edit mode; iPad gets a grid of quiet previews.
struct TabSwitcherView: View {
    @Bindable var model: BrowserModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        NavigationStack {
            Group {
                if sizeClass == .regular {
                    TabGrid(model: model, onOpen: open, onNew: newTab)
                } else {
                    TabList(model: model, onOpen: open, onNew: newTab)
                }
            }
            .navigationTitle("Tabs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if sizeClass == .regular {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") { dismiss() }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button(action: newTab) { Image(systemName: "plus") }
                    }
                } else {
                    ToolbarItem(placement: .topBarLeading) {
                        EditButton()
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: newTab) { Image(systemName: "plus") }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
            }
        }
    }

    private func open(_ tab: Tab) {
        model.select(tab)
        dismiss()
    }

    private func newTab() {
        model.newTab()
        dismiss()
    }
}

// MARK: - List

/// The phone's tab list: a page's title and host, a close button, and reordering behind Edit.
struct TabList: View {
    @Bindable var model: BrowserModel
    let onOpen: (Tab) -> Void
    let onNew: () -> Void

    var body: some View {
        List {
            Section {
                if model.tabs.isEmpty {
                    ContentUnavailableView("No Tabs", systemImage: "rectangle.on.rectangle",
                                           description: Text("Open a tab to start browsing."))
                }
                ForEach(model.tabs) { tab in
                    HStack(spacing: 8) {
                        Button {
                            onOpen(tab)
                        } label: {
                            TabListRow(tab: tab, selected: model.selectedID == tab.id)
                        }
                        .buttonStyle(.plain)

                        Button {
                            model.close(tab)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 30, height: 30)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Close \(tab.displayTitle)")
                    }
                    .listRowBackground(model.selectedID == tab.id ? ZigzagChrome.tint.opacity(0.12) : Color(.secondarySystemGroupedBackground))
                    .swipeActions(edge: .trailing) {
                        Button("Close", role: .destructive) { model.close(tab) }
                    }
                }
                .onMove { offsets, destination in
                    model.tabs.move(fromOffsets: offsets, toOffset: destination)
                }
            }

            Section {
                Button(action: onNew) {
                    Label("New Tab", systemImage: "plus")
                }
            }
        }
        .listStyle(.insetGrouped)
    }
}

private struct TabListRow: View {
    let tab: Tab
    let selected: Bool

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color(.tertiarySystemFill))
                Image(systemName: "globe")
                    .font(.system(size: 18, weight: .light))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 2) {
                Text(tab.displayTitle)
                    .font(.subheadline.weight(selected ? .semibold : .regular))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(tab.displayHost.isEmpty ? "New Tab" : tab.displayHost)
                    .font(.caption)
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

// MARK: - Grid

/// The iPad's tab overview: previews without snapshots, reorder by dragging, and a plain new-tab tile.
struct TabGrid: View {
    @Bindable var model: BrowserModel
    let onOpen: (Tab) -> Void
    let onNew: () -> Void

    private let columns = [GridItem(.adaptive(minimum: 160, maximum: 230), spacing: 16)]

    var body: some View {
        ScrollView {
            if model.tabs.isEmpty {
                ContentUnavailableView("No Tabs", systemImage: "rectangle.on.rectangle",
                                       description: Text("Open a tab to start browsing."))
                    .padding(.top, 60)
            } else {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
                    ForEach(model.tabs) { tab in
                        TabCard(tab: tab,
                                selected: model.selectedID == tab.id,
                                onOpen: { onOpen(tab) },
                                onClose: { model.close(tab) })
                            .draggable(tab.id.uuidString)
                            .dropDestination(for: String.self) { items, _ in
                                guard let first = items.first,
                                      let dragged = UUID(uuidString: first),
                                      dragged != tab.id else { return false }
                                model.moveTab(dragged, before: tab.id)
                                return true
                            }
                            .contextMenu {
                                Button {
                                    model.close(tab)
                                } label: {
                                    Label("Close Tab", systemImage: "xmark")
                                }
                                Button {
                                    model.moveTab(tab.id, by: -1)
                                } label: {
                                    Label("Move Left", systemImage: "arrow.left")
                                }
                                .disabled(index(of: tab) == 0)
                                Button {
                                    model.moveTab(tab.id, by: 1)
                                } label: {
                                    Label("Move Right", systemImage: "arrow.right")
                                }
                                .disabled(index(of: tab) == model.tabs.count - 1)
                            }
                    }

                    newTabTile
                }
                .padding(16)
            }
        }
        .background(ZigzagChrome.pageGround)
    }

    private var newTabTile: some View {
        Button(action: onNew) {
            VStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .light))
                Text("New Tab")
                    .font(.caption)
            }
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .aspectRatio(4 / 3, contentMode: .fit)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(ZigzagChrome.hairline,
                                  style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
            }
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("New Tab")
    }

    private func index(of tab: Tab) -> Int {
        model.tabs.firstIndex(where: { $0.id == tab.id }) ?? 0
    }
}

/// One tab's preview: its title on a sheet of quiet paper, its host underneath, and a close mark at the corner.
private struct TabCard: View {
    let tab: Tab
    let selected: Bool
    let onOpen: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                Button(action: onOpen) {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(ZigzagChrome.quietGround)
                        .aspectRatio(4 / 3, contentMode: .fit)
                        .overlay {
                            VStack(spacing: 8) {
                                Image(systemName: "globe")
                                    .font(.system(size: 26, weight: .ultraLight))
                                    .foregroundStyle(.tertiary)
                                Text(tab.displayTitle)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(3)
                                    .padding(.horizontal, 16)
                            }
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(selected ? ZigzagChrome.tint : ZigzagChrome.hairline,
                                              lineWidth: selected ? 2 : 0.5)
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .background(.regularMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .padding(7)
                .accessibilityLabel("Close \(tab.displayTitle)")
            }

            Text(tab.displayHost.isEmpty ? "New Tab" : tab.displayHost)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .padding(.horizontal, 2)
        }
        .accessibilityElement(children: .contain)
    }
}
