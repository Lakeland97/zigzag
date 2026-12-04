import AVFAudio
import AVFoundation
import AVKit
import Observation
import UIKit
import WebKit

/// The Mac's floating mini player, answered with the system's Picture in Picture.
///
/// iOS does not let a browser own a floating window. What it has is the system PiP window, the same one Safari's
/// video uses. WebKit already puts a `<video>` into PiP but does not expose the `AVPictureInPictureController` it uses
/// internally. The public AVKit route is an `AVPictureInPictureController` over an `AVPlayerLayer`, so this type does
/// two honest things:
///
/// 1. if WebKit says the page's own video supports PiP, it asks the video element to enter PiP, which keeps the real
///    video (cookies, subtitles, live streams) in WebKit;
/// 2. otherwise, if the page exposes a directly playable source, it starts an `AVPlayer`/`AVPlayerLayer` and PiP from
///    that, as a fallback for a direct file or HLS URL.
///
/// There is no custom floating window. The one-point view added to the web view is the inline anchor AVKit requires,
/// not a mini player drawn by Zigzag.
///
/// Honest limits: this is compiled but not run on a device or simulator in this checkout. A blob/MSE or DRM video has
/// no direct URL for AVPlayer, so it depends on the WebKit path; a page video that has no PiP support has no answer.
/// PiP that survives leaving the app also needs the shell's Info.plist to declare the `audio` background mode, which
/// is outside this additive slice. The shell should keep one `MiniPlayer` per tab and call `stop()` before releasing
/// it: removing the inline anchor is main-actor work, so there is no automatic cleanup in `deinit`.
@MainActor
@Observable
final class MiniPlayer: NSObject {
    enum Status: Equatable {
        case idle
        case starting
        case playing
        case stopped
        case unavailable(String)
    }

    private(set) var status: Status = .idle

    /// Called after `status` changes, for a shell that wants a non-observation signal.
    @ObservationIgnored var onStatusChange: (() -> Void)?

    @ObservationIgnored private weak var webView: WKWebView?
    @ObservationIgnored private var controller: AVPictureInPictureController?
    @ObservationIgnored private var player: AVPlayer?
    @ObservationIgnored private var inlineLayer: AVPlayerLayer?
    @ObservationIgnored private var anchor: UIView?
    @ObservationIgnored private var usesWebKitPiP = false
    @ObservationIgnored private var pausedPageVideo = false

    static var isSupported: Bool { AVPictureInPictureController.isPictureInPictureSupported() }

    init(webView: WKWebView) {
        self.webView = webView
        super.init()
    }

    /// The tab's real page, when there is one. A stand-in page in tests has no web view, and no PiP.
    convenience init?(tab: Tab) {
        guard let page = tab.page as? WKWebPage else { return nil }
        self.init(webView: page.webView)
    }

    /// Whether the page currently has a `<video>`. A shell uses this to show or hide its PiP button.
    static func pageHasVideo(in webView: WKWebView) async -> Bool {
        let value = try? await webView.evaluateJavaScript("!!document.querySelector('video');")
        if let bool = value as? Bool { return bool }
        return (value as? NSNumber)?.boolValue ?? false
    }

    /// Start the best PiP the page allows. Safe to call again after a stop or a failure.
    func start() async {
        guard Self.isSupported else {
            status = .unavailable("Picture in Picture is not supported on this device.")
            notify()
            return
        }
        guard status != .starting, status != .playing else { return }
        guard let probe = await probeVideo() else {
            status = .unavailable("This page has no video to play in Picture in Picture.")
            notify()
            return
        }

        if probe.supportsPiP, await enterWebKitPiP() {
            return
        }

        if let url = URL(string: probe.source), Self.isDirectMediaURL(url) {
            await startDetachedPlayer(url: url, from: probe.currentTime)
            return
        }

        status = .unavailable("This video has no direct source AVPlayer can open, and WebKit does not offer Picture in Picture for it.")
        notify()
    }

    /// Stop whichever PiP route is running.
    func stop() {
        if let controller, controller.isPictureInPictureActive {
            controller.stopPictureInPicture()
            return
        }

        if usesWebKitPiP {
            usesWebKitPiP = false
            webView?.evaluateJavaScript("document.querySelector('video')?.webkitSetPresentationMode?.('inline');") { _, _ in }
        }

        cleanUpDetachedPlayer()
        if status == .starting || status == .playing { status = .stopped }
        notify()
    }

    // MARK: Page probe

    private struct VideoProbe {
        let source: String
        let currentTime: Double
        let supportsPiP: Bool
    }

    private static let probeScript = """
    (() => {
      const video = document.querySelector('video');
      if (!video) { return null; }
      return {
        source: video.currentSrc || video.src || '',
        currentTime: Number(video.currentTime) || 0,
        supportsPiP: !!(video.webkitSupportsPresentationMode &&
                       video.webkitSupportsPresentationMode('picture-in-picture'))
      };
    })();
    """

    private func probeVideo() async -> VideoProbe? {
        guard let webView else { return nil }
        guard let value = try? await webView.evaluateJavaScript(Self.probeScript),
              let info = value as? [String: Any],
              let source = info["source"] as? String,
              !source.isEmpty else { return nil }

        return VideoProbe(
            source: source,
            currentTime: (info["currentTime"] as? NSNumber)?.doubleValue ?? 0,
            supportsPiP: (info["supportsPiP"] as? NSNumber)?.boolValue ?? false
        )
    }

    private static func isDirectMediaURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        return ["http", "https", "file"].contains(scheme)
    }

    // MARK: AVKit route

    private func startDetachedPlayer(url: URL, from seconds: Double) async {
        guard let webView else {
            status = .unavailable("This tab has no web view.")
            notify()
            return
        }

        let player = AVPlayer(url: url)
        let layer = AVPlayerLayer(player: player)
        layer.videoGravity = .resizeAspect
        layer.frame = CGRect(x: 0, y: 0, width: 1, height: 1)

        // AVKit needs the player layer in a hierarchy; one point is enough, and is not a custom floating window.
        let anchor = UIView(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
        anchor.isUserInteractionEnabled = false
        anchor.layer.addSublayer(layer)
        webView.addSubview(anchor)

        guard let controller = AVPictureInPictureController(playerLayer: layer) else {
            anchor.removeFromSuperview()
            status = .unavailable("Picture in Picture cannot start for this video.")
            notify()
            return
        }

        // The page's own video would otherwise keep playing under the detached player. Do this only after the
        // controller exists, so a failed start never leaves the page paused. AVKit reports a real failure through
        // its delegate; checking `isPictureInPicturePossible` here would reject a player that is still becoming ready.
        _ = try? await webView.evaluateJavaScript("document.querySelector('video')?.pause();")
        pausedPageVideo = true

        controller.delegate = self
        self.anchor = anchor
        self.inlineLayer = layer
        self.player = player
        self.controller = controller
        status = .starting

        // Video playback, not a one-off sound: this is what keeps audio going when the person leaves the app.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)

        if seconds > 0 {
            _ = await player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
        }
        player.play()
        controller.startPictureInPicture()
        notify()
    }

    private func cleanUpDetachedPlayer() {
        controller?.delegate = nil
        controller = nil
        player?.pause()
        player = nil
        inlineLayer?.removeFromSuperlayer()
        inlineLayer = nil
        anchor?.removeFromSuperview()
        anchor = nil

        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)

        if pausedPageVideo {
            pausedPageVideo = false
            webView?.evaluateJavaScript("document.querySelector('video')?.play();") { _, _ in }
        }
    }

    // MARK: WebKit route

    /// WebKit owns this PiP, so AVKit gives us no stop callback. `status` is accurate at start; if the person closes
    /// the system window without telling the shell, `stop()` is the only correction, and a stale `.playing` makes
    /// `start()` a no-op until then.
    private func enterWebKitPiP() async -> Bool {
        guard let webView else { return false }
        let script = """
        (() => {
          const video = document.querySelector('video');
          if (!video || !video.webkitSupportsPresentationMode ||
              !video.webkitSupportsPresentationMode('picture-in-picture')) { return false; }
          video.webkitSetPresentationMode('picture-in-picture');
          return true;
        })();
        """

        let value = try? await webView.evaluateJavaScript(script)
        let started: Bool
        if let bool = value as? Bool {
            started = bool
        } else if let number = value as? NSNumber {
            started = number.boolValue
        } else {
            started = false
        }

        if started {
            usesWebKitPiP = true
            status = .playing
            notify()
        }
        return started
    }

    private func notify() {
        onStatusChange?()
    }
}

extension MiniPlayer: @preconcurrency AVPictureInPictureControllerDelegate {
    func pictureInPictureControllerDidStartPictureInPicture(_ controller: AVPictureInPictureController) {
        status = .playing
        notify()
    }

    func pictureInPictureControllerDidStopPictureInPicture(_ controller: AVPictureInPictureController) {
        cleanUpDetachedPlayer()
        status = .stopped
        notify()
    }

    func pictureInPictureController(_ controller: AVPictureInPictureController,
                                    failedToStartPictureInPictureWithError error: Error) {
        cleanUpDetachedPlayer()
        status = .unavailable(error.localizedDescription)
        notify()
    }
}
