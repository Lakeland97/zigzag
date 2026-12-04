import SwiftUI

/// The address field: a capsule that selects all on focus, offers the library while typing, and leaves cancellation
/// to the bar around it.
struct AddressBar: View {
    @Bindable var model: BrowserModel
    @FocusState.Binding var focused: Bool
    @State private var selection: TextSelection?
    @State private var store = LibraryStore.shared

    private var suggestions: [AddressSuggestion] {
        AddressSuggestions.make(query: model.addressText,
                                bookmarks: store.bookmarks,
                                history: store.history)
    }

    var body: some View {
        VStack(spacing: 6) {
            if focused, !suggestions.isEmpty {
                suggestionList
            }
            field
        }
        .onChange(of: focused) { _, isFocused in
            if isFocused {
                model.isEditingAddress = true
                selectAll()
            } else {
                selection = nil
                // Focus left the field without a submission: the bar goes back to the page's address.
                if model.isEditingAddress {
                    model.isEditingAddress = false
                    model.syncAddress()
                }
            }
        }
    }

    private var field: some View {
        HStack(spacing: 6) {
            if model.selected?.isSecure == true, !model.addressText.isEmpty {
                Image(systemName: "lock.fill")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            TextField("Search or Enter Address", text: $model.addressText, selection: $selection)
                .accessibilityIdentifier("ZigzagAddressField")
                .textFieldStyle(.plain)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .submitLabel(.go)
                .focused($focused)
                .onSubmit(submit)

            if focused, !model.addressText.isEmpty {
                Button {
                    selection = nil
                    model.addressText = ""
                    selection = TextSelection(insertionPoint: model.addressText.startIndex)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear Address")
            }
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 36)
        .background(ZigzagChrome.quietGround, in: Capsule())
        .overlay {
            Capsule()
                .strokeBorder(focused ? ZigzagChrome.tint.opacity(0.55) : .clear, lineWidth: 1)
        }
        .contentShape(Capsule())
        .simultaneousGesture(TapGesture().onEnded { focused = true })
        .accessibilityElement(children: .contain)
    }

    private var suggestionList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(suggestions) { suggestion in
                    Button {
                        open(suggestion)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: suggestion.kind == .bookmark ? "bookmark.fill" : "clock")
                                .font(.footnote)
                                .foregroundStyle(ZigzagChrome.tint)
                                .frame(width: 18)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(suggestion.title)
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text(suggestion.url.host()?.withoutWWW ?? suggestion.url.absoluteString)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(suggestion.title), \(suggestion.url.host() ?? suggestion.url.absoluteString)")

                    if suggestion.id != suggestions.last?.id {
                        Divider().padding(.leading, 40)
                    }
                }
            }
        }
        .frame(height: min(CGFloat(suggestions.count) * 56, 280))
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(ZigzagChrome.hairline.opacity(0.5), lineWidth: 0.5)
        }
    }

    /// Select the address the way every browser does on focus, so typing replaces rather than appends.
    private func selectAll() {
        guard !model.addressText.isEmpty else {
            selection = nil
            return
        }
        selection = TextSelection(range: model.addressText.startIndex..<model.addressText.endIndex)
    }

    private func submit() {
        model.submitAddress()
        focused = false
    }

    private func open(_ suggestion: AddressSuggestion) {
        selection = nil
        model.addressText = suggestion.url.absoluteString
        model.submitAddress()
        focused = false
    }
}
