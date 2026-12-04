import Foundation
import UIKit

/// The Mac's download-rule actions, as iOS can answer them.
///
/// `Zigzag/Web/DownloadRules.swift` lets a rule hand a link or file to an app (`openApp`), open a URL (`openURL`),
/// run a script (`runScript`), or call a JSON-RPC/XML-RPC service (`jsonRPC`). iOS has no `Process`, no
/// `NSAppleScript`, no arbitrary app launch by path, and no way to keep a background service alive the way the Mac
/// can. The *handoff* survives; the mechanism changes.
///
/// This is deliberately not the Mac's rule model. There is no matcher, no editor, no persistence and no Codable
/// shape here: those belong to the Mac. This enum is the small, pure mapping from an intent to what an iPhone or
/// iPad can actually do with it, and it exists so the answer can be tested rather than claimed.
enum HandoffKind: Equatable, Sendable {
    /// Open a web address. `handToApp == true` asks iOS to give it to whichever installed app claims the scheme or
    /// universal link (`UIApplication.open`); `handToApp == false` keeps it in Zigzag's own web view.
    case openURL(handToApp: Bool)

    /// Give a downloaded file to an app that claims its type, through the document interaction controller or the
    /// share sheet. The person (or iOS) chooses the app; the rule cannot name one by path.
    case handFile(fileURL: URL)

    /// Run a Shortcuts shortcut where the Mac would run a script. This is either an `AppIntent` exposed by the app or
    /// the `shortcuts://run-shortcut` x-callback URL.
    case shortcut(name: String)

    /// The Mac's JSON-RPC, script or named-app action, performed by the Mac after a "Send to Mac" request.
    case desktopService

    /// What iOS can do for this kind and what it must leave to the Mac.
    var capability: HandoffCapability {
        switch self {
        case .openURL(handToApp: true):
            return HandoffCapability(
                verdict: .reinterpreted,
                mechanisms: [.openInApp],
                does: "Asks iOS to open the address in whichever installed app claims its scheme or universal link. The system chooses the app; Zigzag cannot target one by path.",
                delegates: nil,
                limit: "A custom scheme needs its app installed; a universal link may open Safari; when more than one app claims the link iOS decides."
            )

        case .openURL(handToApp: false):
            return HandoffCapability(
                verdict: .real,
                mechanisms: [.openInZigzag],
                does: "Loads the address in a Zigzag tab, exactly as the Mac's Open URL action can keep a web address in the browser.",
                delegates: nil,
                limit: nil
            )

        case .handFile(let fileURL):
            let name = fileURL.lastPathComponent
            return HandoffCapability(
                verdict: .reinterpreted,
                mechanisms: [.documentInteraction, .shareSheet],
                does: "Offers \(name.isEmpty ? "the downloaded file" : name) to apps that claim its type through the document interaction controller or the share sheet.",
                delegates: nil,
                limit: "The rule cannot name a destination app or a folder the way a Mac rule can; iOS offers the apps that claim the type and the person chooses."
            )

        case .shortcut(let name):
            let shown = name.trimmingCharacters(in: .whitespacesAndNewlines)
            return HandoffCapability(
                verdict: .reinterpreted,
                mechanisms: [.shortcuts],
                does: "Runs the Shortcut named \"\(shown)\" through the shortcuts URL scheme (or an AppIntent), so the automation the person already installed does the work.",
                delegates: nil,
                limit: "There is no shell, no argv and no AppleScript: a Mac script has to be expressed as a Shortcut first, and a Shortcut that does not exist cannot be run."
            )

        case .desktopService:
            return HandoffCapability(
                verdict: .handedToMac,
                mechanisms: [.sendToMacQueue],
                does: "Records the address or file in the Send to Mac queue and shows it as pending.",
                delegates: "The Mac performs the JSON-RPC/XML-RPC call, script or named-app action. The transport is not implemented in this proof of concept: InMemorySendToMacQueue records items and nothing leaves the device.",
                limit: "Until a real transport exists, this is a queue with no sender."
            )
        }
    }

    /// False only for the action whose work the Mac has to do.
    var isPerformedOnDevice: Bool { capability.isPerformedOnDevice }

    /// The `shortcuts://` x-callback URL for a shortcut, with an optional text input. `nil` when the name is blank.
    static func shortcutURL(named name: String, input: String? = nil) -> URL? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        var components = URLComponents()
        components.scheme = "shortcuts"
        components.host = "run-shortcut"

        var query = [URLQueryItem(name: "name", value: trimmed)]
        if let input, !input.isEmpty {
            query.append(URLQueryItem(name: "input", value: input))
        }
        components.queryItems = query

        return components.url
    }
}

/// What one handoff capability actually is, in terms the matrix can state without guessing.
struct HandoffCapability: Equatable, Sendable {
    /// The verdict a handoff action can have. The matrix's fourth label, "stub", describes plumbing (a queue or an
    /// extension note) rather than an action, so it is not a `HandoffKind` verdict.
    enum Verdict: String, CaseIterable, Sendable {
        /// iOS does the whole thing.
        case real
        /// The capability survives; the mechanism or its scope is different, and that is visible in `limit`.
        case reinterpreted
        /// The work cannot happen on the device; the Mac has to do it.
        case handedToMac
    }

    /// The route a capability uses.
    enum Mechanism: String, CaseIterable, Sendable {
        case openInApp
        case openInZigzag
        case shareSheet
        case documentInteraction
        case shortcuts
        case sendToMacQueue
    }

    let verdict: Verdict
    let mechanisms: [Mechanism]
    /// One sentence for what iOS itself does.
    let does: String
    /// What the Mac must do instead or as well, or nil when iOS needs no help.
    let delegates: String?
    /// The honest caveat a reader should know before calling the feature done.
    let limit: String?

    var isPerformedOnDevice: Bool { verdict != .handedToMac }
}

// MARK: - Doing it

/// The platform calls behind the capability descriptions. They are intentionally thin: no rule engine, no UI, no
/// presentation decisions. The shell owns the button and the view controller that presents a share sheet.
@MainActor
enum HandoffActions {
    /// `.openURL(handToApp: true)`. Returns whether an installed app accepted the address.
    @discardableResult
    static func openInAnotherApp(_ url: URL) async -> Bool {
        await UIApplication.shared.open(url, options: [:])
    }

    /// `.handFile(fileURL:)`, the share sheet route. On iPad the presenter must supply a popover source.
    static func shareSheet(for fileURL: URL) -> UIActivityViewController {
        UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
    }

    /// `.handFile(fileURL:)`, the "Open In" route for apps that claim the file's type.
    static func documentInteractionController(for fileURL: URL) -> UIDocumentInteractionController {
        UIDocumentInteractionController(url: fileURL)
    }

    /// `.shortcut(name:)`. Returns whether the Shortcuts app accepted the request.
    @discardableResult
    static func runShortcut(named name: String, input: String? = nil) async -> Bool {
        guard let url = HandoffKind.shortcutURL(named: name, input: input) else { return false }
        return await UIApplication.shared.open(url, options: [:])
    }

    /// `.desktopService`: record the request in whichever queue the app supplies. Nothing leaves the device in the
    /// stub; see `InMemorySendToMacQueue`.
    @discardableResult
    static func sendToMac(_ payload: CrossDevicePayload,
                          using queue: some SendToMacQueue,
                          at date: Date = Date()) -> CrossDeviceItem {
        queue.send(payload, at: date)
    }
}
