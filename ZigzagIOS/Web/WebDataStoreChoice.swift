import WebKit

/// Which data store a page gets. Private tabs are ephemeral; the identity is kept separate from WebKit so the rule
/// can be tested without making a web view.
enum WebDataStoreChoice: Equatable {
    case persistent
    case ephemeral

    static func forPrivate(_ isPrivate: Bool) -> WebDataStoreChoice {
        isPrivate ? .ephemeral : .persistent
    }

    func makeStore() -> WKWebsiteDataStore {
        switch self {
        case .persistent: return .default()
        case .ephemeral: return .nonPersistent()
        }
    }
}
