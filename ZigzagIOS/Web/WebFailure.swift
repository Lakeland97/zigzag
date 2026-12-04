import Foundation

/// The failures a person actually meets, in words they can act on, plus the case where a link belongs to another app.
///
/// WebKit hands back `NSError`s in `NSURLErrorDomain` and `WebKitErrorDomain`; this turns the codes a browser shows
/// into a small typed set. A cancelled load is not a failure — the person moved on — so its initialiser returns nil.
enum WebFailure: Equatable {
    case offline
    case hostNotFound
    case certificate
    case timedOut
    case connectionRefused
    case pageCrashed
    case externalScheme(String)
    case other(String)

    init?(error: Error) {
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain {
            switch ns.code {
            case NSURLErrorCancelled:
                return nil
            case NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost,
                 NSURLErrorDataNotAllowed, NSURLErrorInternationalRoamingOff, NSURLErrorCallIsActive:
                self = .offline
            case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed:
                self = .hostNotFound
            case NSURLErrorSecureConnectionFailed, NSURLErrorServerCertificateHasBadDate,
                 NSURLErrorServerCertificateUntrusted, NSURLErrorServerCertificateHasUnknownRoot,
                 NSURLErrorServerCertificateNotYetValid, NSURLErrorClientCertificateRejected,
                 NSURLErrorClientCertificateRequired:
                self = .certificate
            case NSURLErrorTimedOut:
                self = .timedOut
            case NSURLErrorCannotConnectToHost:
                self = .connectionRefused
            case NSURLErrorBadURL:
                self = .other("This address isn't valid.")
            case NSURLErrorUnsupportedURL:
                self = .other("This address isn't supported.")
            case NSURLErrorHTTPTooManyRedirects:
                self = .other("The site redirected too many times.")
            case NSURLErrorBadServerResponse, NSURLErrorCannotParseResponse,
                 NSURLErrorCannotDecodeContentData, NSURLErrorCannotDecodeRawData,
                 NSURLErrorZeroByteResource:
                self = .other("The site sent something the browser couldn't read.")
            case NSURLErrorAppTransportSecurityRequiresSecureConnection:
                self = .other("This site can't be loaded securely.")
            default:
                self = .other(Self.sentence(from: ns.localizedDescription))
            }
            return
        }
        // WebKit reports a navigation cancelled by a policy decision as frameLoadInterruptedByPolicyChange.
        if ns.domain == "WebKitErrorDomain", ns.code == 102 {
            return nil
        }
        self = .other(Self.sentence(from: ns.localizedDescription))
    }

    /// A sentence for an error that has no page to show it, such as a failed download.
    static func sentence(for error: Error) -> String {
        (WebFailure(error: error) ?? .other("The page couldn't be loaded.")).sentence
    }

    var sentence: String {
        switch self {
        case .offline:
            return "You're offline. Check your connection and try again."
        case .hostNotFound:
            return "The server couldn't be found. Check the address and try again."
        case .certificate:
            return "The connection isn't private. This site's certificate can't be trusted."
        case .timedOut:
            return "The site took too long to respond."
        case .connectionRefused:
            return "The site refused the connection."
        case .pageCrashed:
            return "The page stopped responding. Reload to try again."
        case .externalScheme(let scheme):
            let name = scheme.isEmpty ? "this link" : "\(scheme): links"
            return "No app on this device can open \(name)."
        case .other(let text):
            return text
        }
    }

    private static func sentence(from text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "The page couldn't be loaded." }
        if let last = trimmed.last, ".!?".contains(last) { return trimmed }
        return trimmed + "."
    }
}
