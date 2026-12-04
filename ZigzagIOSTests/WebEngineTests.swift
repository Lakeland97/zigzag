import Foundation
import Testing
@testable import ZigzagIOS

/// The pure decisions behind the web engine: which scheme belongs where, what a failure says, how zoom is bounded,
/// which store a private page gets, and whether the bundled rule JSON is usable. WebKit itself is not tested here.
struct WebEngineTests {
    // MARK: Navigation

    @Test func webSchemesStayInThePage() {
        let addresses = [
            "https://example.com",
            "http://example.com/path",
            "about:blank",
            "file:///private/var/tmp/page.html",
            "data:text/plain,hello",
            "blob:https://example.com/identifier",
            "javascript:void(0)",
        ]
        for address in addresses {
            #expect(WebNavigationPolicy.decide(url: URL(string: address), shouldDownload: false) == .allow,
                    "expected \(address) to stay in the page")
        }
    }

    @Test func linksForOtherAppsLeaveThePage() {
        let mail = URL(string: "mailto:hello@example.com")!
        let phone = URL(string: "tel:+15551234567")!
        let store = URL(string: "itms-apps://apps.apple.com/app/id1")!
        #expect(WebNavigationPolicy.decide(url: mail, shouldDownload: false) == .external(mail))
        #expect(WebNavigationPolicy.decide(url: phone, shouldDownload: false) == .external(phone))
        #expect(WebNavigationPolicy.decide(url: store, shouldDownload: false) == .external(store))
    }

    @Test func aDownloadDecisionWinsOverTheScheme() {
        let url = URL(string: "https://example.com/file.zip")!
        #expect(WebNavigationPolicy.decide(url: url, shouldDownload: true) == .download)
    }

    @Test func aMissingSchemeIsNotTreatedAsAnotherApp() {
        #expect(WebNavigationPolicy.decide(url: URL(fileURLWithPath: "/tmp/page"), shouldDownload: false) == .allow)
        #expect(WebNavigationPolicy.decide(url: nil, shouldDownload: false) == .allow)
    }

    // MARK: Failures

    @Test func cancellationIsNotAFailure() {
        #expect(WebFailure(error: URLError(.cancelled)) == nil)
        #expect(WebFailure(error: NSError(domain: "WebKitErrorDomain", code: 102)) == nil)
    }

    @Test func commonNetworkFailuresBecomeSentences() {
        let offline = WebFailure(error: URLError(.notConnectedToInternet))
        #expect(offline == .offline)
        #expect(offline?.sentence == "You're offline. Check your connection and try again.")

        #expect(WebFailure(error: URLError(.cannotFindHost)) == .hostNotFound)
        #expect(WebFailure(error: URLError(.dnsLookupFailed)) == .hostNotFound)
        #expect(WebFailure(error: URLError(.serverCertificateUntrusted)) == .certificate)
        #expect(WebFailure(error: URLError(.secureConnectionFailed)) == .certificate)
        #expect(WebFailure(error: URLError(.timedOut)) == .timedOut)
    }

    @Test func everyFailureSentenceEndsInPunctuation() {
        let errors: [Error] = [
            URLError(.notConnectedToInternet),
            URLError(.cannotFindHost),
            URLError(.serverCertificateUntrusted),
            URLError(.timedOut),
            URLError(.cannotConnectToHost),
            NSError(domain: NSURLErrorDomain, code: -9999),
            NSError(domain: "SomeOtherDomain", code: 1),
        ]
        for error in errors {
            let sentence = WebFailure.sentence(for: error)
            #expect(sentence.hasSuffix(".") || sentence.hasSuffix("!") || sentence.hasSuffix("?"))
            #expect(!sentence.isEmpty)
        }
    }

    @Test func aMissingAppIsATypedFailureWithTheSchemeInIt() {
        let failure = WebFailure.externalScheme("mailto")
        #expect(failure.sentence.contains("mailto:"))
        #expect(failure.sentence.hasSuffix("."))
    }

    // MARK: Zoom

    @Test func zoomClampsToTheSupportedRange() {
        #expect(WebZoom.clamp(0.25) == 0.5)
        #expect(WebZoom.clamp(0.5) == 0.5)
        #expect(WebZoom.clamp(1.25) == 1.25)
        #expect(WebZoom.clamp(2.0) == 2.0)
        #expect(WebZoom.clamp(8) == 2.0)
    }

    @Test func nonsenseZoomFallsBackToOne() {
        #expect(WebZoom.clamp(.nan) == 1.0)
        #expect(WebZoom.clamp(.infinity) == 1.0)
    }

    @Test func aMissingZoomPreferenceIsOne() {
        let suite = "WebEngineTests.zoom.missing.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(WebZoom.stored(in: defaults) == 1.0)
    }

    @Test func zoomRoundTripsThroughDefaultsAndIsClamped() {
        let suite = "WebEngineTests.zoom.roundtrip.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        WebZoom.store(1.4, in: defaults)
        #expect(WebZoom.stored(in: defaults) == 1.4)

        WebZoom.store(9, in: defaults)
        #expect(WebZoom.stored(in: defaults) == 2.0)
    }

    // MARK: Private tabs

    @Test func privateTabsUseAnEphemeralDataStore() {
        #expect(WebDataStoreChoice.forPrivate(true) == .ephemeral)
        #expect(WebDataStoreChoice.forPrivate(false) == .persistent)
    }

    // MARK: Content rules

    @Test func contentRuleJSONIsValidated() {
        let valid = Data(#"[{"trigger":{"url-filter":".*"},"action":{"type":"block"}}]"#.utf8)
        #expect(ContentBlockingRules.validate(valid) != nil)
        #expect(ContentBlockingRules.validate(Data("{}".utf8)) == nil)
        #expect(ContentBlockingRules.validate(Data("[]".utf8)) == nil)
        #expect(ContentBlockingRules.validate(Data("not json".utf8)) == nil)
    }

    @Test func theContentBlockerIdentifierIsStable() {
        #expect(ContentBlockingRules.identifier == "zigzag-ios-content-blocking")
        #expect(ContentBlockingRules.resourceName == "ContentBlockingRules")
    }
}
