# Zigzag on iOS: a proof of concept in the same repository

This branch answers one question: **how much of Zigzag can run on an iPhone or iPad while the Mac app stays the
same app, built from the same tree?** It is a proof of concept in the strict sense: it must **launch and work** on a
simulator — browse, switch tabs, keep bookmarks and history — not merely compile. `scripts/ios-run.sh` is the gate. It is arranged so the Mac app
barely notices it exists, which is the property that decides whether it can live on `main` at all.

## The rule that keeps `main` cross-patchable

**Everything iOS is additive.** The Mac app's files are not moved, renamed, or refactored. The iOS app is a second
Xcode project (`ZigzagIOS.xcodeproj`, generated from `project.yml`) that *consumes* Mac source files by path and adds
its own shell in `ZigzagIOS/`.

- No edits to `Zigzag.xcodeproj` or `Zigzag/Info.plist`.
- No files moved out of `Zigzag/`.
- A Mac file may gain a **one-line** `#if canImport(AppKit)` guard where it is genuinely shared. Every such edit is
  listed in `docs/ios-port/SHARED.md`, so a merge conflict is at most one line and a reviewer can see the whole
  surface.
- New iOS-only code lives under `ZigzagIOS/`. Removing the folder and the two project files leaves `main` exactly as
  it was.

That is the test for every change below: **if this branch were dropped, would `main` be byte-identical?**

## It runs

The screenshot at `docs/ios-port/running.png` is the app on an iPhone 18 Pro simulator (iOS 27.2), taken by
`scripts/ios-run.sh`: DuckDuckGo loaded over the network, the address bar showing its URL, and the toolbar's back,
forward, bookmark, share, find, library, tabs and settings controls live. The launch script was fixed to stop
attaching to the console — `simctl launch --console-pty` never returns while the app is alive, so it hung exactly when
it should have reported success.

## What runs today

`ZigzagIOS` builds for `iphonesimulator` and contains:

- a SwiftUI shell: address bar, back/forward, reload/stop, progress, error state;
- one `WKWebView` per tab, swapped by SwiftUI (`ZigzagIOS/Web/WKWebPage.swift`);
- tabs, selection, address parsing and search (`ZigzagIOS/Core/`);
- bookmarks, history and downloads in one Library sheet, persisted to JSON in the app's container;
- downloads through `WKDownload` into the app's Documents folder, shareable through the share sheet;
- a settings screen (search engine, ad blocking);
- stub `AVPictureInPictureController` plumbing for what the Mac calls the mini player.

## What was reinterpreted, and what was not possible

See `docs/ios-port/MATRIX.md` for the per-feature table. In short:

| Mac feature | iOS answer |
|---|---|
| Downloads panel, dock badge | Documents folder + share sheet; no background downloads outside the app |
| Handoff rules (open app, run script, JSON-RPC) | **URL and file handoffs are possible**: open in another app, share sheet, Shortcuts, `NSUserActivity` to the Mac. The *action kinds* change, not the concept. |
| Mini player / auto-PiP | `AVPictureInPictureController` on the `WKWebView` — the system's own PiP, not a floating panel |
| Extensions (`WKWebExtension`) | available on iOS 18.4+; this PoC notes the API and does not ship a store |
| MCP server, headless bridge, AppleScript, `Process` | **not possible** in an App Store sandbox; the port notes the desktop bridge as the answer |
| Multiple windows, sidebar, command bar | one scene, sheets, and a `NavigationStack`; iPad gets a sidebar adaptation |

## Build

```sh
scripts/ios-build.sh            # xcodegen + xcodebuild for the simulator SDK
scripts/ios-test.sh             # unit tests, when a simulator runtime is installed
```

`xcodegen` is the only tool needed beyond Xcode. The generated project is committed so the branch opens without it.

## The honest limits

- **Not run on a device or simulator yet** in this checkout unless a simulator runtime is installed; the SDK build is
  the gate here.
- Shared code is a small, deliberate set. The Mac app's stores reach for AppKit and the shared database, so the PoC
  keeps its own small library store rather than pretending `BookmarkStore` compiles.
- No sync, no profiles, no extension store, no passwords beyond the generator, no reader mode.
