import SwiftUI

/// Find on the page, laid over its top edge. The page owns the search; the bar only says what and which way.
struct FindBar: View {
    @Bindable var model: BrowserModel
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.footnote)
                .foregroundStyle(.secondary)

            TextField("Find in Page", text: $model.findQuery)
                .textFieldStyle(.plain)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focused)
                .submitLabel(.search)
                .onSubmit { model.updateFind() }
                .onChange(of: model.findQuery) { _, _ in model.updateFind() }

            Button {
                model.selected?.page.find(model.findQuery, forward: false)
            } label: {
                Image(systemName: "chevron.up")
            }
            .buttonStyle(.plain)
            .disabled(model.findQuery.isEmpty)
            .accessibilityLabel("Previous Match")

            Button {
                model.selected?.page.find(model.findQuery, forward: true)
            } label: {
                Image(systemName: "chevron.down")
            }
            .buttonStyle(.plain)
            .disabled(model.findQuery.isEmpty)
            .accessibilityLabel("Next Match")

            Button("Done", action: close)
                .font(.subheadline.weight(.medium))
                .buttonStyle(.plain)
                .foregroundStyle(ZigzagChrome.tint)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 42)
        .background(.bar)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(ZigzagChrome.hairline.opacity(0.5))
                .frame(height: 0.5)
        }
        .onAppear {
            focused = true
            model.updateFind()
        }
    }

    private func close() {
        model.isFinding = false
        model.findQuery = ""
        focused = false
    }
}
