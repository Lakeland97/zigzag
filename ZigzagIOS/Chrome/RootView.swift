import SwiftUI

/// The iPhone/iPad shell: the page, and the bar that drives it.
///
/// Where the Mac has a window with a sidebar, a tab strip, a command bar and floating panels, this has one screen.
/// Tabs live behind a sheet; bookmarks, history and downloads behind another.
struct RootView: View {
    @State private var model = BrowserModel(startURL: URL(string: "https://duckduckgo.com")!)
    @FocusState private var addressFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            pageArea
            BrowserBar(model: model, addressFocused: $addressFocused)
        }
        .sheet(isPresented: $model.showingLibrary) {
            LibraryView(model: model)
        }
        .sheet(isPresented: $model.showingSettings) {
            SettingsView(model: model)
        }
        .sheet(isPresented: Binding(get: { false }, set: { _ in })) {
            EmptyView()
        }
        .onChange(of: model.selectedID) { _, _ in model.syncAddress() }
        .background(Color(.systemBackground))
    }

    @ViewBuilder
    private var pageArea: some View {
        if let tab = model.selected {
            WebViewHost(page: tab.page)
                .id(tab.id)
                .overlay(alignment: .top) {
                    if tab.isLoading, tab.progress < 1 {
                        ProgressView(value: tab.progress)
                            .progressViewStyle(.linear)
                            .tint(.accentColor)
                            .frame(height: 2)
                    }
                }
                .overlay {
                    if let error = tab.errorText {
                        ContentUnavailableView("Can't Open Page", systemImage: "wifi.exclamationmark", description: Text(error))
                    }
                }
        } else {
            ContentUnavailableView("No Tabs", systemImage: "rectangle.on.rectangle")
        }
    }
}

/// A page's `UIView`, placed in SwiftUI. One per tab; the `.id` on the caller swaps it when the tab changes.
struct WebViewHost: UIViewRepresentable {
    let page: any WebPage

    func makeUIView(context: Context) -> UIView { page.view }

    func updateUIView(_ uiView: UIView, context: Context) {}
}

/// The address bar and its buttons, at the bottom where a thumb reaches them.
struct BrowserBar: View {
    @Bindable var model: BrowserModel
    @FocusState.Binding var addressFocused: Bool

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                Button { model.selected?.goBack() } label: {
                    Image(systemName: "chevron.backward")
                }
                .disabled(model.selected?.canGoBack != true)

                Button { model.selected?.goForward() } label: {
                    Image(systemName: "chevron.forward")
                }
                .disabled(model.selected?.canGoForward != true)

                addressField

                Button {
                    if model.selected?.isLoading == true { model.selected?.stop() } else { model.selected?.reload() }
                } label: {
                    Image(systemName: model.selected?.isLoading == true ? "xmark" : "arrow.clockwise")
                }
            }
            .padding(.horizontal, 12)

            HStack {
                Button { model.showingLibrary = true } label: {
                    Label("Library", systemImage: "book")
                }
                Spacer()
                Text(model.selected?.displayHost ?? "")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Button { model.showingSettings = true } label: {
                    Label("Settings", systemImage: "gearshape")
                }
            }
            .font(.caption)
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var addressField: some View {
        HStack(spacing: 6) {
            if model.selected?.isSecure == true {
                Image(systemName: "lock.fill").font(.caption2).foregroundStyle(.secondary)
            }
            TextField("Search or Enter Address", text: $model.addressText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .focused($addressFocused)
                .onSubmit { model.submitAddress(); addressFocused = false }
                .onTapGesture { model.isEditingAddress = true }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color(.secondarySystemBackground), in: Capsule())
    }
}

#Preview {
    RootView()
}
