import SwiftUI

/// The shell's settings: the handful of choices a browser on a phone needs, in one form.
///
/// The layout rows write through the `stored` setters in `ChromeLayoutSettings.swift` and hand the new value back to
/// the shell, so the bar and the sidebar change as the choice is made rather than at the next launch.
struct SettingsView: View {
    @Bindable var model: BrowserModel
    @Binding var barPlacement: BarPlacement
    @Binding var sidebarStyle: SidebarStyle
    @Binding var sidebarOrder: SidebarOrder
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Search") {
                    Picker("Search Engine", selection: $model.searchEngine) {
                        ForEach(SearchEngine.allCases) { engine in
                            Text(engine.name).tag(engine)
                        }
                    }
                }
                Section("Privacy") {
                    Toggle("Block Ads and Trackers", isOn: $model.blocksAds)
                }
                Section("Toolbar") {
                    Picker("Placement", selection: placementBinding) {
                        ForEach(BarPlacement.allCases) { placement in
                            Label(placement.title, systemImage: placement.symbol).tag(placement)
                        }
                    }
                }
                Section("Sidebar") {
                    Picker("Style", selection: styleBinding) {
                        ForEach(SidebarStyle.allCases) { style in
                            Label(style.title, systemImage: style.symbol).tag(style)
                        }
                    }
                    Picker("Order", selection: orderBinding) {
                        ForEach(SidebarOrder.allCases) { order in
                            Label(order.title, systemImage: order.symbol).tag(order)
                        }
                    }
                }
                Section("About") {
                    LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                    LabeledContent("Engine", value: "WebKit")
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var placementBinding: Binding<BarPlacement> {
        Binding(get: { barPlacement },
                set: { BarPlacement.stored = $0; barPlacement = $0 })
    }

    private var styleBinding: Binding<SidebarStyle> {
        Binding(get: { sidebarStyle },
                set: { SidebarStyle.stored = $0; sidebarStyle = $0 })
    }

    private var orderBinding: Binding<SidebarOrder> {
        Binding(get: { sidebarOrder },
                set: { SidebarOrder.stored = $0; sidebarOrder = $0 })
    }
}
