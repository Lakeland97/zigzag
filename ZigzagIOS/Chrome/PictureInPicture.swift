import SwiftUI

/// The shell's Picture in Picture button: the iOS answer to the Mac's floating mini player.
///
/// The Mac keeps a video in a panel of its own when you leave the app. iOS has no floating window an app may draw, so
/// the system's PiP is the equivalent: the video survives leaving the app, without a second window to manage. The
/// button only appears on a page that actually has a video, and says why when the video offers no PiP route.
struct PictureInPictureButton: View {
    let tab: Tab
    @State private var player: MiniPlayer?
    @State private var hasVideo = false
    @State private var showingReason: String?

    var body: some View {
        Group {
            if hasVideo {
                Button {
                    if player?.status == .playing {
                        player?.stop()
                    } else {
                        Task {
                            if player == nil { player = MiniPlayer(tab: tab) }
                            await player?.start()
                            if case .unavailable(let reason) = player?.status { showingReason = reason }
                        }
                    }
                } label: {
                    Image(systemName: player?.status == .playing ? "pip.exit" : "pip.enter")
                }
                .accessibilityLabel(player?.status == .playing ? "Leave Picture in Picture" : "Picture in Picture")
            }
        }
        .task(id: tab.id) {
            player = MiniPlayer(tab: tab)
            if let page = tab.page as? WKWebPage {
                hasVideo = await MiniPlayer.pageHasVideo(in: page.webView)
            }
        }
        .onChange(of: tab.url) { _, _ in
            Task {
                if let page = tab.page as? WKWebPage {
                    hasVideo = await MiniPlayer.pageHasVideo(in: page.webView)
                }
            }
        }
        .alert("Picture in Picture", isPresented: Binding(get: { showingReason != nil }, set: { if !$0 { showingReason = nil } })) {
            Button("OK", role: .cancel) { showingReason = nil }
        } message: {
            Text(showingReason ?? "")
        }
    }
}
