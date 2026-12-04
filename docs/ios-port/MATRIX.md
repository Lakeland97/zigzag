# Zigzag on iOS: the honest feature matrix

Read `PORTING.md` first for why this branch exists. This page is the per-feature answer: **what the Mac does, what
the iOS proof of concept does instead, and which of the four verdicts applies.** A verdict is only "real" when there
is code in this branch that performs the work on the device.

| Verdict | Meaning |
|---|---|
| **real** | The iPhone or iPad does the job itself. |
| **reinterpreted** | The job still happens on the device, but the mechanism or its scope is different; the difference is named. |
| **stub** | The shape exists — a type, a queue, an API note — but there is no real store, transport, loader or UI behind it yet. |
| **handed to the Mac** | The device cannot do it in an App Store sandbox. The request goes to the Mac; on this branch the "going" is only a record in a queue. |

The build gate is the SDK build (`scripts/ios-build.sh`). Nothing here has been run on a physical device, and no
simulator runtime is installed in this checkout, so runtime claims are marked as such.

## The handoff rules — the Mac's `DownloadRuleAction`, answered

The Mac's rule engine (`Zigzag/Web/DownloadRules.swift`) has matching, an editor, folders, token substitution, app
paths, script argv and RPC parameters. **The iOS slice deliberately does not copy that engine.** It keeps the four
*action intents* and gives each an iOS verdict in `ZigzagIOS/Handoff/HandoffKinds.swift`.

| Mac rule action | iOS `HandoffKind` | What iOS actually does | Verdict |
|---|---|---|---|
| **Open URL** (keep the address in Zigzag) | `.openURL(handToApp: false)` | Loads the address in a Zigzag tab. | **real** |
| **Open App** / **Open URL** (hand the link to another app) | `.openURL(handToApp: true)` | `UIApplication.shared.open` gives the URL to whichever installed app claims its scheme or universal link. The system chooses. A Mac rule can name an app by path; iOS cannot. | **reinterpreted** — handoff works, app targeting does not |
| **Hand a downloaded file** / **Open File** | `.handFile(fileURL:)` | `UIDocumentInteractionController` for apps that claim the type, plus `UIActivityViewController` and the share sheet. The person or iOS picks the app; the rule cannot name a destination app or folder. | **reinterpreted** — the file is handed off, the chooser replaces the named app |
| **Run Script** | `.shortcut(name:)` | The `shortcuts://run-shortcut?name=…` callback URL (or an `AppIntent`), so a Shortcut the person already installed does the work. No `Process`, no shell, no `NSAppleScript`, no argv. | **reinterpreted** — script becomes Shortcut |
| **JSON-RPC / XML-RPC** | `.desktopService` | Records the address or file in the Send to Mac queue. The Mac performs the service call. The queue is in memory and has no transport, so this is a request to do it later, not a delivery. | **handed to the Mac** — queue is a **stub** |

### Why those verdicts, concretely

- `HandoffKind.openURL(handToApp: true).capability` is `.reinterpreted` and names `openInApp`; its `limit` says the
  system chooses the app. `openURL(handToApp: false)` is the only `.real` one because it is Zigzag's own web view.
- `HandoffKind.handFile` names both `documentInteraction` and `shareSheet` and says the rule cannot name a destination
  app. That is the honest difference from the Mac's `NSWorkspace` "open with this app".
- `HandoffKind.shortcut` is `.reinterpreted`: the automation exists only if the person built it in Shortcuts. There
  is no way to run an arbitrary downloaded script.
- `HandoffKind.desktopService` is the only `.handedToMac`. Its `delegates` text names the missing transport rather
  than implying the Mac already receives it.

## Handoff plumbing

| Mac feature | iOS answer | Verdict | Where |
|---|---|---|---|
| Hand the page you are reading to the Mac (Handoff) | `NSUserActivityTypeBrowsingWeb` carrying the tab URL; the receive side is a `View` modifier using `onContinueUserActivity` that opens the URL in a new tab. | **reinterpreted** — the standard iOS channel, but the Mac app must adopt the same activity type, and the modifier is not attached in this additive slice. | `ZigzagIOS/Handoff/ContinuityHandoff.swift` |
| "Send to Mac" (the Mac-only JSON-RPC/script/app action) | `SendToMacQueue` protocol with `InMemorySendToMacQueue`: records a URL or file and its timestamp, exposes pending items, can mark delivered or remove. **No transport.** | **stub** — the queue is real code; nothing leaves the device and nothing is persisted. | `ZigzagIOS/Handoff/CrossDevice.swift` |
| Floating mini player | `AVPictureInPictureController` / system PiP over the tab's video. It first asks WebKit's own `<video>` to enter PiP (the real video stays in WebKit); if WebKit cannot, it uses an `AVPictureInPictureController` over an `AVPlayer`/`AVPlayerLayer` for a direct media URL. No custom floating window. | **reinterpreted** — system PiP, not a Zigzag-owned panel. Compiled, not wired to a button, not runtime-tested. | `ZigzagIOS/Handoff/MiniPlayer.swift` |
| Safari-compatible extensions (`WKWebExtension`) | `WKWebExtensionController` exists on iOS 18.4+; this branch records the availability and lists what the Mac's store and bridge would need. No store, no loader, no extension context, no settings UI. | **stub** — API note only. | `ZigzagIOS/Handoff/ExtensionsNote.swift` |
| Extension store / install / update / per-site exclusions | Not ported. The Mac's catalogue and review process have no iOS counterpart here. | **stub** — named, not built. | `ExtensionsNote.missingPieces` |

### What is not real even though the type exists

- `ContinuityHandoff` advertises an activity when `update(for:)` is called, but nothing in the shell calls it yet.
  The receive modifier `.continueZigzagActivity(into:)` is ready, but `RootView` and the app entry point are another
  slice's files. Receiving also needs `NSUserActivityTypeBrowsingWeb` in `NSUserActivityTypes` in `Info.plist`; that
  one-line shell change is intentionally not in this additive slice.
- `MiniPlayer` has no button in the shell. The AVKit route cannot open blob/MSE or DRM video; the WebKit route depends
  on the page's video supporting PiP. PiP that survives backgrounding also needs the `audio` background mode in the
  shell's `Info.plist`, which is outside this slice.
- `InMemorySendToMacQueue` is not Zigzag Sync. It does not persist, discover a Mac, retry, or send. A real transport
  would implement the `SendToMacQueue` protocol and replace it.

## The rest of the PoC, as it stands on `ios-poc`

These rows are here so the handoff work is not mistaken for the whole port. They describe the existing iOS shell, not
new code from the handoff slice.

| Mac feature | iOS answer | Verdict | Evidence |
|---|---|---|---|
| Tabs, address bar, back/forward, reload/stop, progress, error state | SwiftUI shell with one `WKWebView` per tab, swapped by SwiftUI. | **real** | `ZigzagIOS/Core/`, `ZigzagIOS/Chrome/RootView.swift`, `ZigzagIOS/Web/WKWebPage.swift` |
| Downloads panel and dock badge | `WKDownload` into the app's Documents/Downloads folder and the share sheet. No background downloading outside the app, and no dock badge exists on iOS. The folder is not visible in the Files app until the shell adds `UIFileSharingEnabled` / `LSSupportsOpeningDocumentsInPlace`. | **reinterpreted** | `ZigzagIOS/Downloads/DownloadsModel.swift`, `LibraryLists.swift` |
| Bookmarks, history, library | One Library sheet backed by JSON in the app container. | **real** | `ZigzagIOS/Library/` |
| Settings (search engine, ad blocking) | Settings sheet; content-rule lists. | **real** | `ZigzagIOS/Settings/`, `WebPage.setContentRules` |
| One window, sidebar, tab strip, command bar | One scene and sheets. The Mac's window/sidebar geometry has no iOS equivalent here. | **reinterpreted** — a shell, not a window system | `ZigzagIOS/Chrome/RootView.swift` |
| Multiple windows / tab tear-off | Not implemented. `UIApplicationSupportsMultipleScenes` is true but the shell is one scene. | **stub** | `ZigzagIOS/Info.plist`, `RootView.swift` |
| Profiles and sync | Not implemented. | **stub** — absent | — |
| Password generator | The shared generator compiles, but there is no password UI or AutoFill integration in the shell. | **stub** — the type, not the feature | `Zigzag/Passwords/` in `project.yml` |
| Reader mode, per-site permissions, extension store | Not implemented. | **stub** — absent | — |
| MCP server, headless bridge, AppleScript, `Process`, arbitrary background service | Cannot run in the iOS App Store sandbox. The answer is the Mac, reached through the Send to Mac path once a transport exists. | **handed to the Mac** | no device code; `CrossDevice.swift` is only the queue |

## What the Mac's rule engine still has that iOS does not

The action *kinds* are mirrored, not the engine. Still missing on iOS: `startsWith` / `contains` / `endsWith` /
`regex` / `fileType` matching, match scope (downloads vs links and downloads), the Add Rule editor, per-rule folders,
token substitution, a named application path, script arguments, RPC endpoint/method/parameters and XML-RPC style.
An iOS rule store would need a deliberate product decision about which of those are worth a phone UI; the PoC does
not guess.

## The comparison in one sentence

Everything that is a **URL operation** or a **file operation** survives on iOS; everything that is a **process, a
script runtime, a named desktop app, or a desktop service** becomes a Shortcut or a request to the Mac, and the
request queue is a stub until a transport exists.
