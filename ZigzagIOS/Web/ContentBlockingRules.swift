import Foundation

/// The bundled content-blocker list. It is one JSON array of WebKit content rules, kept in the app bundle so the
/// engine compiles it once; a missing or malformed file quietly means no blocking rather than a broken page.
enum ContentBlockingRules {
    static let identifier = "zigzag-ios-content-blocking"
    static let resourceName = "ContentBlockingRules"
    static let resourceExtension = "json"

    static func bundled(in bundle: Bundle = .main) -> String? {
        guard let url = bundle.url(forResource: resourceName, withExtension: resourceExtension),
              let data = try? Data(contentsOf: url) else { return nil }
        return validate(data)
    }

    /// Returns the JSON text for WebKit's compiler when it is a non-empty array, otherwise nil.
    static func validate(_ data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data),
              let rules = object as? [Any],
              !rules.isEmpty,
              let text = String(data: data, encoding: .utf8) else { return nil }
        return text
    }
}
