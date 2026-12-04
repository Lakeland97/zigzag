import Foundation

/// A "Send to Mac" request: a web address or a downloaded file.
enum CrossDevicePayload: Equatable, Sendable {
    case url(URL)
    case file(URL)

    /// What a list row would show. A URL keeps its whole address; a file keeps its name.
    var displayName: String {
        switch self {
        case .url(let url): url.absoluteString
        case .file(let url): url.lastPathComponent
        }
    }
}

/// One item waiting for (or recorded as having reached) the Mac.
struct CrossDeviceItem: Identifiable, Equatable, Sendable {
    let id: UUID
    let payload: CrossDevicePayload
    /// When the person asked to send it.
    let createdAt: Date
    /// When the transport said it arrived. `nil` until then; the stub never sets it on its own.
    private(set) var deliveredAt: Date?

    init(id: UUID = UUID(),
         payload: CrossDevicePayload,
         createdAt: Date,
         deliveredAt: Date? = nil) {
        self.id = id
        self.payload = payload
        self.createdAt = createdAt
        self.deliveredAt = deliveredAt
    }

    var isPending: Bool { deliveredAt == nil }

    mutating func markDelivered(at date: Date) {
        deliveredAt = date
    }
}

/// The interface a real transport would implement. The shell and the handoff kinds can be written against this
/// today; swapping in Zigzag Sync, AirDrop, a shared App Group container or a Mac-side receiver later changes only
/// the implementation.
///
/// Honest limit: **there is no transport in this proof of concept.** `InMemorySendToMacQueue` records requests in
/// memory and loses them when the app exits. Do not read "pending" as "on its way"; read it as "not handed over".
@MainActor
protocol SendToMacQueue: AnyObject {
    /// Everything recorded, newest first.
    var items: [CrossDeviceItem] { get }
    /// The subset with no delivery timestamp, newest first.
    var pending: [CrossDeviceItem] { get }

    @discardableResult
    func send(_ payload: CrossDevicePayload, at date: Date) -> CrossDeviceItem
    func markDelivered(_ id: UUID, at date: Date)
    func remove(_ id: UUID)
}

extension SendToMacQueue {
    @discardableResult
    func send(url: URL, at date: Date = Date()) -> CrossDeviceItem {
        send(.url(url), at: date)
    }

    @discardableResult
    func send(file: URL, at date: Date = Date()) -> CrossDeviceItem {
        send(.file(file), at: date)
    }
}

/// The only implementation in the port: a list. It is a stub, not a sync engine.
///
/// It records a URL or file with the time the person asked, keeps the request while the app is running, and lets the
/// caller mark one delivered or remove it. There is no persistence, no network, no Mac discovery and no retry.
@MainActor
final class InMemorySendToMacQueue: SendToMacQueue {
    private(set) var items: [CrossDeviceItem] = []

    var pending: [CrossDeviceItem] { items.filter(\.isPending) }

    @discardableResult
    func send(_ payload: CrossDevicePayload, at date: Date = Date()) -> CrossDeviceItem {
        let item = CrossDeviceItem(payload: payload, createdAt: date)
        items.insert(item, at: 0)
        return item
    }

    func markDelivered(_ id: UUID, at date: Date = Date()) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].markDelivered(at: date)
    }

    func remove(_ id: UUID) {
        items.removeAll { $0.id == id }
    }
}
