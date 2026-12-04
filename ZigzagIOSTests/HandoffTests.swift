import Foundation
import Testing
@testable import ZigzagIOS

/// The mapping the matrix relies on: every Mac handoff intent has an iOS route, and the route says honestly whether
/// iOS finishes the job or the Mac has to.
struct HandoffCapabilityTests {
    @Test func keepingAURLInZigzagIsFullyOnDevice() {
        let capability = HandoffKind.openURL(handToApp: false).capability

        #expect(capability.verdict == .real)
        #expect(capability.mechanisms == [.openInZigzag])
        #expect(capability.delegates == nil)
        #expect(capability.limit == nil)
        #expect(capability.isPerformedOnDevice)
        #expect(HandoffKind.openURL(handToApp: false).isPerformedOnDevice)
    }

    @Test func handingAURLToAnotherAppLetsIOSChooseTheClaimant() {
        let capability = HandoffKind.openURL(handToApp: true).capability

        #expect(capability.verdict == .reinterpreted)
        #expect(capability.mechanisms == [.openInApp])
        // iOS can open it; what it cannot do is name the app by path the way a Mac rule can.
        #expect(capability.delegates == nil)
        #expect(capability.limit != nil)
        #expect(capability.isPerformedOnDevice)
    }

    @Test func aFileUsesTheShareSheetAndDocumentInteraction() {
        let file = URL(fileURLWithPath: "/tmp/report.pdf")
        let capability = HandoffKind.handFile(fileURL: file).capability

        #expect(capability.verdict == .reinterpreted)
        #expect(capability.mechanisms.contains(.documentInteraction))
        #expect(capability.mechanisms.contains(.shareSheet))
        #expect(capability.does.contains("report.pdf"))
        #expect(capability.delegates == nil)
        #expect(capability.limit != nil)
        #expect(capability.isPerformedOnDevice)
    }

    @Test func aShortcutReplacesAScriptAndUsesTheCallbackURL() throws {
        let kind = HandoffKind.shortcut(name: "Save to Notes")
        let capability = kind.capability

        #expect(capability.verdict == .reinterpreted)
        #expect(capability.mechanisms == [.shortcuts])
        #expect(capability.delegates == nil)
        #expect(capability.isPerformedOnDevice)

        let url = try #require(HandoffKind.shortcutURL(named: "Save to Notes"))
        #expect(url.scheme == "shortcuts")
        #expect(url.host() == "run-shortcut")
        let name = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "name" })?.value
        #expect(name == "Save to Notes")
        #expect(HandoffKind.shortcutURL(named: "   ") == nil)
    }

    @Test func aDesktopServiceIsTheOneThingHandedToTheMac() {
        let capability = HandoffKind.desktopService.capability

        #expect(capability.verdict == .handedToMac)
        #expect(capability.mechanisms == [.sendToMacQueue])
        #expect(capability.delegates != nil)
        #expect(capability.limit != nil)
        #expect(!capability.isPerformedOnDevice)
        #expect(!HandoffKind.desktopService.isPerformedOnDevice)
    }

    @Test func everyKindExplainsItself() {
        let kinds: [HandoffKind] = [
            .openURL(handToApp: true),
            .openURL(handToApp: false),
            .handFile(fileURL: URL(fileURLWithPath: "/tmp/a.pdf")),
            .shortcut(name: "A Shortcut"),
            .desktopService,
        ]

        for kind in kinds {
            #expect(!kind.capability.does.isEmpty)
            #expect(!kind.capability.mechanisms.isEmpty)
        }
    }
}

/// Continuity's production side is just an activity; there is no network or system call until it becomes current.
@MainActor
struct ContinuityHandoffTests {
    @Test func aWebPageBecomesABrowsingActivity() throws {
        let url = URL(string: "https://example.com/a")!
        let activity = try #require(ContinuityHandoff.makeActivity(for: url, title: "Example"))

        #expect(activity.activityType == NSUserActivityTypeBrowsingWeb)
        #expect(activity.webpageURL == url)
        #expect(activity.title == "Example")
        #expect(activity.isEligibleForHandoff)
        #expect(!activity.isEligibleForSearch)
    }

    @Test func nonWebPagesAreNotHandedOff() {
        #expect(ContinuityHandoff.makeActivity(for: URL(string: "about:blank")!, title: nil) == nil)
    }
}

/// The queue is deliberately only a list. These tests pin the part that is real: recording and pending-state.
@MainActor
struct SendToMacQueueTests {    @Test func recordsURLsAndFilesWithTheTimeTheyWereAskedFor() throws {
        let queue = InMemorySendToMacQueue()
        let earlier = Date(timeIntervalSince1970: 100)
        let later = Date(timeIntervalSince1970: 200)
        let url = URL(string: "https://example.com/article")!
        let file = URL(fileURLWithPath: "/tmp/report.pdf")

        queue.send(url: url, at: earlier)
        queue.send(file: file, at: later)

        #expect(queue.items.count == 2)
        #expect(queue.pending.count == 2)

        let newest = try #require(queue.pending.first)
        #expect(newest.payload == .file(file))
        #expect(newest.createdAt == later)

        let oldest = try #require(queue.pending.last)
        #expect(oldest.payload == .url(url))
        #expect(oldest.createdAt == earlier)
        #expect(queue.pending.filter(\.isPending).count == queue.pending.count)
    }

    @Test func deliveryKeepsTheRecordButTakesItOutOfPending() throws {
        let queue = InMemorySendToMacQueue()
        let url = URL(string: "https://example.com")!
        let item = queue.send(url: url, at: Date(timeIntervalSince1970: 100))
        let delivered = Date(timeIntervalSince1970: 300)

        queue.markDelivered(item.id, at: delivered)

        #expect(queue.pending.isEmpty)
        #expect(queue.items.count == 1)
        let saved = try #require(queue.items.first)
        #expect(saved.deliveredAt == delivered)
        #expect(!saved.isPending)
    }

    @Test func removingAnItemDropsIt() {
        let queue = InMemorySendToMacQueue()
        let item = queue.send(file: URL(fileURLWithPath: "/tmp/report.pdf"))

        queue.remove(item.id)

        #expect(queue.items.isEmpty)
        #expect(queue.pending.isEmpty)
    }

    @Test func aPayloadKnowsWhatAListRowShouldCallIt() {
        let url = URL(string: "https://example.com/article")!
        let file = URL(fileURLWithPath: "/tmp/report.pdf")

        #expect(CrossDevicePayload.url(url).displayName == url.absoluteString)
        #expect(CrossDevicePayload.file(file).displayName == "report.pdf")
    }
}
