#if canImport(WebKit)
import WebKit

/// The extension story, written down where it compiles but deliberately not implemented.
///
/// `WKWebExtensionController` is the same WebExtensions API family the Mac app uses for Safari-compatible
/// extensions, and it is available on iOS 18.4+ (macOS 15.4+, visionOS 2.4+). The class existing is not an extension
/// store. This proof of concept has no store, no loader, no installed-extension list, no per-site exclusion UI and no
/// bridge to the Mac's extension data; this type only states that, and names what the Mac's store and bridge would
/// have to bring over before an iOS Zigzag could load one.
///
/// The safeguard is the API itself: every use is behind `#available(iOS 18.4, *)`, and nothing here constructs a
/// controller or reads an extension bundle.
@MainActor
enum ExtensionsNote {
    /// The API and its floor. `WKWebExtensionController` is the class that would manage contexts.
    static let apiAvailability = "WKWebExtensionController — iOS 18.4+, macOS 15.4+ (Safari 18.4 and later)."

    static var isAvailableOnThisOS: Bool {
        if #available(iOS 18.4, *) { return true }
        return false
    }

    /// Referencing the type under the availability guard proves the SDK has it; constructing it would need a store
    /// and a loader, which this slice does not have.
    @available(iOS 18.4, *)
    static var controllerTypeName: String {
        String(describing: WKWebExtensionController.self)
    }

    /// What the Mac's extension store and bridge would need before this could be more than a note.
    static let missingPieces: [String] = [
        "Store: a signed catalogue, download/update path and review process for extension bundles.",
        "Loader: construct WKWebExtensionController and one WKWebExtensionContext per profile, load the bundle, and surface load errors.",
        "Bridge: implement WKWebExtensionControllerDelegate for tabs, permissions, native messaging and extension action popovers.",
        "Policy: map Zigzag's site permissions and extension site exclusions onto WebExtension match patterns and the context's denied sites.",
        "UI: an extensions settings screen, per-extension enable/disable, and an install-from-file path.",
        "Sharing: a way to move an installed extension (and its storage) between the Mac and the phone, which the Mac's store does not have today.",
    ]

    /// The sentence the matrix uses, kept next to the API it describes.
    static let verdict = "Note only: the API exists on iOS 18.4+, the store and loader do not."
}
#endif
