import Foundation

/// One row under the address field: a page from history or a bookmark, and nothing else.
struct AddressSuggestion: Identifiable, Equatable {
    enum Kind: Equatable {
        case bookmark
        case history
    }

    let id: String
    let title: String
    let url: URL
    let kind: Kind

    init(title: String, url: URL, kind: Kind) {
        self.title = title
        self.url = url
        self.kind = kind
        self.id = "\(kind == .bookmark ? "bookmark" : "history"):\(url.absoluteString)"
    }
}

/// What the address bar offers while someone types. Pure and order-stable, so the rule can be tested without a view.
enum AddressSuggestions {
    /// Matches the typed text against a page's title, its address, and its host without `www.`.
    ///
    /// Bookmarks come first because they are places the person chose to keep; history follows newest-first. A page
    /// that is both appears once, as a bookmark.
    static func make(query: String,
                     bookmarks: [Bookmark],
                     history: [Visit],
                     limit: Int = 8) -> [AddressSuggestion] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, limit > 0 else { return [] }

        var seen: Set<String> = []
        var suggestions: [AddressSuggestion] = []

        func add(title: String, url: URL, kind: AddressSuggestion.Kind) {
            let key = url.absoluteString.lowercased()
            guard !seen.contains(key) else { return }
            seen.insert(key)
            suggestions.append(AddressSuggestion(title: title, url: url, kind: kind))
        }

        for bookmark in bookmarks where matches(trimmed, title: bookmark.title, url: bookmark.url) {
            add(title: bookmark.title, url: bookmark.url, kind: .bookmark)
        }
        for visit in history where matches(trimmed, title: visit.title, url: visit.url) {
            add(title: visit.title, url: visit.url, kind: .history)
        }

        return Array(suggestions.prefix(limit))
    }

    static func matches(_ query: String, title: String, url: URL) -> Bool {
        if title.localizedCaseInsensitiveContains(query) { return true }
        if url.absoluteString.localizedCaseInsensitiveContains(query) { return true }
        if let host = url.host(), host.withoutWWW.localizedCaseInsensitiveContains(query) { return true }
        return false
    }
}
