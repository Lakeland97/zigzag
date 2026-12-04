import Foundation

/// The decisions a tab makes that are the same on every platform: what an address means, which site it belongs to,
/// whether a link leaves that site, what a download is called, how an audio-mute flag reads.
///
/// Nothing here touches a web view, a window or a view, so a second UI can make the same calls the Mac app makes and
/// reach the same answers. `Tab` keeps a one-line forwarder for each, so no call site changed.
/// Host-level answers about an address that need no drawing: which registrable domain a host belongs to. Kept apart
/// from `HostText`, which draws hosts, so a platform without AppKit can still ask.
enum SiteRules {
    /// The host's registrable domain, in the host's own spelling, or nil when it has none (an IP address, a single
    /// label, a public suffix by itself). The list spells international names in Unicode, so a punycode label
    /// ("xn--…") is stood in for by a plain one: only the count of labels the rules match matters.
    nonisolated static func registrableDomain(of host: String) -> String? {
        guard !host.isEmpty, !host.contains(" "), !host.contains(":"), !host.hasPrefix("."), !host.hasSuffix(".") else { return nil }
        let labels = host.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.count > 1, !labels.contains(where: \.isEmpty) else { return nil }
        let masked = labels.map { $0.lowercased().hasPrefix("xn--") ? "zz-idn" : $0.lowercased() }.joined(separator: ".")
        guard let domain = PublicSuffix.registrableDomain(masked) else { return nil }
        let count = domain.split(separator: ".").count
        return labels.suffix(count).joined(separator: ".")
    }
}

enum TabRules {
    /// The bit WebKit sets on an audio element that is muted.
    nonisolated static let audioMutedFlag = 1

    nonisolated static func sameAddress(_ a: URL, _ b: URL) -> Bool {
        if a == b || a.absoluteString == b.absoluteString { return true }
        func tidy(_ url: URL) -> String? {
            guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: true) else { return nil }
            parts.scheme = parts.scheme?.lowercased()
            parts.host = parts.host?.lowercased()
            if let port = parts.port, (parts.scheme == "https" && port == 443) || (parts.scheme == "http" && port == 80) { parts.port = nil }
            if parts.host != nil {
                parts.percentEncodedPath = withoutDotSegments(parts.percentEncodedPath)
                if parts.percentEncodedPath.isEmpty { parts.percentEncodedPath = "/" }
            }
            return parts.string
        }
        guard let left = tidy(a), let right = tidy(b) else { return false }
        return left == right
    }

    /// Removes "." and ".." segments (RFC 3986, 5.2.4).
    nonisolated static func withoutDotSegments(_ path: String) -> String {
        var output: [Substring] = []
        let segments = path.split(separator: "/", omittingEmptySubsequences: false)
        for (index, segment) in segments.enumerated() {
            let isLast = index == segments.count - 1
            switch segment {
            case ".":
                if isLast { output.append("") }
            case "..":
                if output.count > 1 { output.removeLast() }
                if isLast { output.append("") }
            default:
                output.append(segment)
            }
        }
        let joined = output.joined(separator: "/")
        return path.hasPrefix("/") && !joined.hasPrefix("/") ? "/" + joined : joined
    }

    /// Whether the overview should picture a page out of sight: it has a live page that's loaded, it isn't on
    /// screen, and it has no picture yet.
    nonisolated static func needsPictureOutOfSight(hasWebView: Bool, onScreen: Bool, loaded: Bool, hasPicture: Bool) -> Bool {
        hasWebView && !onScreen && loaded && !hasPicture
    }

    /// Whether the snapshot was taken in the other appearance. Unknown counts as current.
    nonisolated static func pictureIsStale(takenDark: Bool?, dark: Bool) -> Bool {
        takenDark.map { $0 != dark } ?? false
    }

    /// A checked Add to Firefox click goes straight to the install sheet, unless downloads from AMO are kept blocked.
    nonisolated static func skipsDownloadQuestion(kept: Bool?) -> Bool { kept != false }

    /// Registrable domain by the Public Suffix List (bbc.co.uk; myapp.vercel.app is separate from evil.vercel.app). A
    /// host without one (IP, single label, a suffix itself) is its own site.
    nonisolated static func site(of url: URL) -> String? {
        guard var host = url.host()?.lowercased(), !host.isEmpty else { return nil }
        if host.hasSuffix(".") { host.removeLast() }
        return SiteRules.registrableDomain(of: host) ?? host
    }

    /// Whether a link you click from `here` to `url` goes to another site, so a tab that keeps its site (a pinned
    /// page, a favorite, a site installed as an app) hands it on. A page that signs you in stays.
    nonisolated static func leavesSite(from here: URL, to url: URL) -> Bool {
        site(of: here) != site(of: url) && !isSignIn(url)
    }

    /// Pages that sign you in to the site you're on, which have to stay in its tab to work.
    nonisolated static func isSignIn(_ url: URL) -> Bool {
        let host = url.host()?.lowercased() ?? ""
        let path = url.path.lowercased()
        return ["accounts.", "login.", "auth.", "signin.", "sso.", "id.", "appleid."].contains { host.hasPrefix($0) }
            || ["/login", "/signin", "/sign-in", "/oauth", "/sso"].contains { path.hasPrefix($0) }
    }

    /// The filename in a Content-Disposition header (extended or plain).
    nonisolated static func filename(from disposition: String) -> String? {
        if let star = disposition.range(of: "filename*=", options: .caseInsensitive) {
            let rest = disposition[star.upperBound...]
            let value = rest.split(separator: ";", maxSplits: 1).first.map(String.init) ?? ""
            let encoded = value.split(separator: "'", maxSplits: 2).last.map(String.init) ?? value
            return encoded.removingPercentEncoding ?? encoded
        }
        guard let plain = disposition.range(of: "filename=", options: .caseInsensitive) else { return nil }
        var value = disposition[plain.upperBound...].split(separator: ";", maxSplits: 1).first.map(String.init) ?? ""
        value = value.trimmingCharacters(in: .whitespaces)
        if value.hasPrefix("\""), value.hasSuffix("\""), value.count >= 2 { value = String(value.dropFirst().dropLast()) }
        return value.isEmpty ? nil : value
    }

    nonisolated static func mutedFlags(_ current: Int, audioMuted: Bool) -> Int {
        audioMuted ? current | audioMutedFlag : current & ~audioMutedFlag
    }

    nonisolated static func isAudioMuted(_ flags: Int) -> Bool { flags & audioMutedFlag != 0 }
}
