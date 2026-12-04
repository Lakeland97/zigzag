# What the Mac app and the iOS app genuinely share

<!-- ios-shared-adopted: 25 -->

This is the maintenance ledger for the iOS proof of concept: every file under `Zigzag/` that the iOS target compiles
by path. Each one is a file that can drift, so the list is deliberately small, evidence-based, and checked by
`scripts/ios-shared-check.sh`.

The rule is the one in `PORTING.md`: **everything iOS is additive**. Mac files keep their names, folders and
contents. A shared file may gain a one-line `#if canImport(AppKit)` guard around an `import AppKit` that iOS does not
need, and every such edit is recorded below. If this branch were dropped, `main` would be byte-identical apart from
that one guard.

## How the survey was done

No file was classified by reading its imports alone.

1. Every `.swift` under `Zigzag/` was typechecked against the iOS 18 simulator SDK:
   `xcrun swiftc -frontend -typecheck -target arm64-apple-ios18.0-simulator -sdk <iphonesimulator sdk> -swift-version 5 -D DEBUG`.
   `-D DEBUG` matters: several Mac files keep their AppKit code behind `#if DEBUG`, and a non-Debug check would have
   called them portable.
2. Each file was first checked on its own; then each file was checked with the whole Mac corpus present, using
   `-primary-file`, so cross-file types resolved and only that file's own errors counted.
3. Finally a closure was run: start from the portable set and repeatedly add every file that compiles against it.
   After one round nothing else unlocked. The boundary in this document is therefore not an estimate; it is where the
   compiler stopped.
4. The 25 adopted paths were added to `project.yml` by hand and `scripts/ios-build.sh` was run. It prints
   `BUILD SUCCEEDED`.

Line counts are `wc -l` at the time of the survey.

## Counts

| Verdict | Files | Lines | Meaning |
|---|---:|---:|---|
| Portable as-is | 32 | 5,321 | Compiles on iOS with no source change, given only other portable files. |
| Portable with a one-line guard | 1 | 124 | Its only source change is `#if canImport(AppKit)` around `import AppKit`. |
| Blocked | 324 | 191,347 | Reaches AppKit UI, `Paths`, `Signal`, profiles, the shared `Library`, `TabManager`, or needs more than one source change. |
| **Total** | **357** | **196,792** | Every `.swift` file under `Zigzag/`. |

Of the 33 portable files, 25 are in the iOS target (3,596 lines: 24 as-is, plus `PageFind`). The other 8 (1,849
lines) compile but are deliberately not adopted; see “Portable, not adopted” below.

So **2.8% of the Mac app's Swift lines are portable** (all but `PageFind`'s 124 lines unchanged). That is the honest
size of the shared core: the parsers, value types and tab/bookmark invariants travel; the stores, views and app
singletons do not.

## Adopted files

These are exactly the `Zigzag/...` paths in `project.yml` that belong to this slice. The first three predate this
branch; the rest were added here.

| File | Lines | Verdict | Why it is shared |
|---|---:|---|---|
| `Zigzag/Passwords/PasswordGenerator.swift` | 146 | as-is | Strong passwords and `passwordrules` parsing; Foundation and Security only. |
| `Zigzag/Passwords/PublicSuffix.swift` | 50 | as-is | Registrable-domain logic behind origin matching. |
| `Zigzag/Passwords/SecretString.swift` | 39 | as-is | Redacting password buffer; no UI or store. |
| `Zigzag/Bookmarks/BookmarkTree.swift` | 255 | as-is | Codable bookmark/folder tree and traversal; no store, paths or views. |
| `Zigzag/Tabs/TabTree.swift` | 364 | as-is | Nested-tab invariants (levels, repair, subtree, descendants) over IDs and parents. |
| `Zigzag/Session/TabStateCache.swift` | 28 | as-is | Decides which tab states must be re-encoded during a session save. |
| `Zigzag/Web/CodeHTML.swift` | 453 | as-is | Code and file HTML renderer with syntax classes. |
| `Zigzag/Web/JSONHTML.swift` | 258 | as-is | JSON tree/table renderer; builds on `CodeHTML`. |
| `Zigzag/Web/PageFind.swift` | 124 | guard | WKWebView find-with-count through long-standing SPI; the AppKit import was unused on iOS. |
| `Zigzag/Web/PermissionPolicy.swift` | 80 | as-is | Permission action/answer/subject value types; no WebKit view or prompt. |
| `Zigzag/Web/ProgressThrottle.swift` | 84 | as-is | Coalesces download progress samples for a UI. |
| `Zigzag/Web/OwnScripts.swift` | 111 | as-is | Removes Zigzag's own `WKUserScript`s without disturbing extension scripts. |
| `Zigzag/Web/BlockedScriptStandIns.swift` | 128 | as-is | FingerprintJS stand-in injection; uses `OwnScripts`. |
| `Zigzag/Web/DarkReaderFixes.swift` | 212 | as-is | Parses Dark Reader's per-site fix configuration. |
| `Zigzag/Sidebar/LiveFeed.swift` | 449 | as-is | RSS 2.0, Atom 1.0 and RSS 1.0 (RDF) parser. |
| `Zigzag/Sidebar/CaptureToggle.swift` | 14 | as-is | `WKMediaCaptureState` display and toggle rules. |
| `Zigzag/Sidebar/EdgeHoverRouting.swift` | 15 | as-is | The edge-hover close decision, as a pure function. |
| `Zigzag/Design/EmojiSearch.swift` | 154 | as-is | Emoji search by Unicode name; CoreText and Foundation. |
| `Zigzag/Support/Words.swift` | 51 | as-is | Locale-aware sentence and list joining. |
| `Zigzag/Support/Cookieless.swift` | 24 | as-is | Cookie-free `URLSession` configuration. |
| `Zigzag/Support/SaveFailure.swift` | 33 | as-is | File-write error reasons. Its strings say “Mac”; iOS can localize them later. |
| `Zigzag/App/PowerSaving.swift` | 32 | as-is | Low Power Mode watcher; `ProcessInfo` only. |
| `Zigzag/Extensions/CRXPackage.swift` | 352 | as-is | CRX3 signature verification, package ID check, and zip reader. |
| `Zigzag/Extensions/XPIPackage.swift` | 70 | as-is | Firefox `.xpi` package rules; uses `PackageZip` from `CRXPackage`. |
| `Zigzag/Extensions/FirefoxManifest.swift` | 70 | as-is | Rewrites a Firefox manifest into the Chrome/WebKit shape. |

## The one-line guard

One Mac file is edited in this slice. `PageFind` is a WebKit find wrapper; its `import AppKit` was only supplying the
Objective-C runtime names that Foundation already supplies on iOS. The guard is true on macOS, so the Mac app builds
exactly the same code.

**`Zigzag/Web/PageFind.swift`, line 1**

```diff
@@ -1,2 +1,4 @@
+#if canImport(AppKit)
 import AppKit
+#endif
 import WebKit
```

Reason: without the guard the iOS target cannot import the file at all; with it the file compiles and Mac behaviour is
unchanged. No other line in `Zigzag/` is modified.

## Portable, not adopted

These compile on iOS but are out of scope for this proof of concept. They are counted in the 33 portable files.

| File | Lines | Why not adopted |
|---|---:|---|
| `Zigzag/App/UpdateReady.swift` | 312 | Sparkle update staging; iOS updates through the App Store. |
| `Zigzag/Extensions/ChromeUniverse.swift` | 94 | Chrome API schema model; only useful with extension compatibility metadata. |
| `Zigzag/MCP/MCPJSON.swift` | 107 | Local MCP server, not part of the iOS PoC. |
| `Zigzag/MCP/MCPHTTP.swift` | 266 | Local MCP server, not part of the iOS PoC. |
| `Zigzag/MCP/MCPEndpoint.swift` | 510 | Local MCP server, not part of the iOS PoC. |
| `Zigzag/MCP/MCPServer.swift` | 296 | Local MCP server, not part of the iOS PoC. |
| `Zigzag/MCP/MCPSetup.swift` | 25 | Local MCP server, not part of the iOS PoC. |
| `Zigzag/Support/MainThreadStack.swift` | 239 | Freeze symbolication for Mac diagnostics; no iOS caller. |

## The wall

The three blocked files whose absence costs the iOS port most. Each is blocked by a Mac type, not by a missing
framework in the SDK.

| File | Lines | Blocking type | What sharing it would buy |
|---|---:|---|---|
| `Zigzag/Web/SessionCookies.swift` | 748 | `Profiles.shared`, `Profile` | Per-profile cookie and session restore; the iOS shell has no equivalent. |
| `Zigzag/Web/ContentBlocker.swift` | 295 | `Signal<Void>` | The Mac ad/tracker policy and rule-list lifecycle; iOS currently has only its own boolean. |
| `Zigzag/Bookmarks/BookmarkStore.swift` | 198 | `Signal`, `Paths` | One bookmark model and store instead of the iOS `LibraryStore` copy. |

Close calls, recorded because they are the next best value and the reason is small:

| File | Lines | Blocker | Note |
|---|---:|---|---|
| `Zigzag/Import/CSVImporter.swift` + `Zigzag/Import/BookmarksHTML.swift` | 292 | `ImportBatch` | `ImportBatch` imports AppKit only to get Foundation re-exported, so iOS needs a guard plus a second `import Foundation` line; the parsers themselves are unchanged. |
| `Zigzag/Tabs/SiteRoutes.swift` | 381 | `Profiles`, `SpaceInfo` | The route matching itself is pure; only the migration helpers and the `Tab`/`TabManager` extension need the Mac app. |
| `Zigzag/Tabs/TabSleep.swift` | 361 | `WindowManager`, `ContentBlocker` | The sleeper policy is pure; the offer/notification path is not. |
| `Zigzag/Web/AdFilters.swift` | 739 | `Paths`, resource bundle | The filter engine needs the downloaded Ghostery engine and list directory. |
| `Zigzag/Passwords/PasswordHealth.swift` | 42 | `Origin` in `PasswordStore` | Reuse and weakness checks are pure; `Origin` lives in the Keychain store, which reaches `NSWorkspace`. |
| `Zigzag/Web/SiteJavaScript.swift` | 125 | `ContentBlocker`, `Diagnostics` | Per-site script policy without the blocker and diagnostics singletons. |

## Full inventory

Every `.swift` file under `Zigzag/`, grouped by folder. “Portable” means it typechecks on the iOS SDK under the
method above; “Blocked” names the first structural blocker, not every one. The total is 357 files.

#### `Zigzag/App`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `App/AboutWindow.swift` | 322 | Blocked | AppKit `NSWindowController` + `Signal` (Mac observer), `SpaceInfo` |
| `App/AcknowledgementsWindow.swift` | 209 | Blocked | AppKit `NSWindowController` + `Tokens` |
| `App/AppDelegate.swift` | 749 | Blocked | AppKit `NSApplicationDelegate` + `Signal` (Mac observer), `ExtensionStore` |
| `App/DebugBridge.swift` | 5025 | Blocked | macOS-only `ScreenCaptureKit` |
| `App/DockProgress.swift` | 101 | Blocked | AppKit `NSApp` + `Signal` (Mac observer), `WindowManager` |
| `App/Feedback.swift` | 48 | Blocked | AppKit `NSWorkspace` + `WindowManager`, `BrowserWindowController` |
| `App/HistoryMenu.swift` | 271 | Blocked | AppKit `NSMenuDelegate` + profiles (`Profiles`), `WindowManager` |
| `App/Library.swift` | 2320 | Blocked | AppKit `NSImage` + `Signal`, `Paths` (Mac folders) |
| `App/MainMenu.swift` | 415 | Blocked | AppKit `NSEvent` + `BrowserWindowController`, `AppDelegate` |
| `App/MoveToApplications.swift` | 101 | Blocked | AppKit `NSApp` + `WindowManager`, `BrowserWindowController` |
| `App/PowerSaving.swift` | 32 | Portable as-is, adopted | compiles unchanged |
| `App/ProblemReport.swift` | 339 | Blocked | AppKit `NSWorkspace` + `ExtensionStore`, profiles (`Profiles`) |
| `App/SavePath.swift` | 404 | Blocked | `TabManager` + `BookmarkFolder` |
| `App/Scripting.swift` | 474 | Blocked | AppKit `NSApp` + `TabManager`, `WindowManager` |
| `App/StayBehind.swift` | 129 | Blocked | AppKit `NSWindow` + `AppDelegate` |
| `App/UpdateReady.swift` | 312 | Portable as-is, not adopted | compiles unchanged |
| `App/UpdateRelaunch.swift` | 96 | Blocked | `Paths` (Mac folders) + `WindowManager` |
| `App/Updater.swift` | 796 | Blocked | macOS-only `Sparkle` |
| `App/ZigzagApplication.swift` | 88 | Blocked | AppKit `NSApplication` + `Diagnostics`, `PopupNotice` |
| `App/ZigzagCard.swift` | 1133 | Blocked | macOS-only `NSFullUserName` + `Paths` (Mac folders), profiles (`Profiles`) |
| `App/main.swift` | 25 | Blocked | `HelperProbe` + `AppDelegate` |

#### `Zigzag/Bookmarks`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `Bookmarks/BookmarkActions.swift` | 280 | Blocked | AppKit `NSMenuItem` + `BrowserWindowController`, `Toast` |
| `Bookmarks/BookmarkExchange.swift` | 278 | Blocked | AppKit `NSOpenPanel` + `BrowserWindowController`, `ImportBatch` |
| `Bookmarks/BookmarkPanel.swift` | 216 | Blocked | AppKit `NSTextFieldDelegate` + `Signal` (Mac observer), `BrowserWindowController` |
| `Bookmarks/BookmarkStore.swift` | 198 | Blocked | `Signal` + `Paths` (Mac folders) |
| `Bookmarks/BookmarkTree.swift` | 255 | Portable as-is, adopted | compiles unchanged |
| `Bookmarks/BookmarksBar.swift` | 571 | Blocked | AppKit `NSImage` + `Signal` (Mac observer), `Signal` |
| `Bookmarks/BookmarksPage.swift` | 626 | Blocked | AppKit `NSApp` + `Signal` (Mac observer), `WindowManager` |

#### `Zigzag/CommandBar`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `CommandBar/CommandBarController.swift` | 1491 | Blocked | AppKit `NSImageView` + `Signal` (Mac observer), profiles (`Profiles`) |
| `CommandBar/CommandBarModel.swift` | 646 | Blocked | AppKit `NSImage` + profile (`Profile`), `TabManager` |
| `CommandBar/CommandBarPlacement.swift` | 109 | Blocked | AppKit `NSRect` + `Tokens` |
| `CommandBar/HistoryLookup.swift` | 94 | Blocked | `HistoryStore` + `HistoryEntry` |
| `CommandBar/InlineCompletion.swift` | 152 | Blocked | `HistoryStore` |
| `CommandBar/SiteSearch.swift` | 233 | Blocked | AppKit `NSColor` + `Signal`, `Tokens` |

#### `Zigzag/Design`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `Design/Atmosphere.swift` | 284 | Blocked | AppKit `NSView` + `Tokens` |
| `Design/Brand.swift` | 971 | Blocked | AppKit `NSColor` + `Signal` (Mac observer), `Signal` |
| `Design/CarriedCopy.swift` | 223 | Blocked | AppKit `NSPanel` + `Tokens` |
| `Design/Components.swift` | 941 | Blocked | AppKit `NSColor` + `Tokens` |
| `Design/ConfirmSheet.swift` | 261 | Blocked | AppKit `NSView` + `ExtensionStore`, profile (`Profile`) |
| `Design/Controls.swift` | 3470 | Blocked | AppKit `NSView` + `Signal` (Mac observer), `Signal` |
| `Design/EmojiSearch.swift` | 154 | Portable as-is, adopted | compiles unchanged |
| `Design/FormSheet.swift` | 462 | Blocked | AppKit `NSView` + `Tokens` |
| `Design/Haptics.swift` | 19 | Blocked | AppKit `NSHapticFeedbackManager` |
| `Design/HostText.swift` | 270 | Blocked | AppKit `NSFont` + `Tokens` |
| `Design/IconChoice.swift` | 528 | Blocked | AppKit `NSImage` + `Tokens` |
| `Design/Materials.swift` | 1183 | Blocked | AppKit `NSColor` + `Tokens` |
| `Design/MaterialsShowcase.swift` | 507 | Blocked | AppKit `NSWindowController` + `Tokens` |
| `Design/MultilineField.swift` | 103 | Blocked | AppKit `NSView` + `Tokens` |
| `Design/Page.swift` | 396 | Blocked | AppKit `NSView` + `PageStyle`, `Tokens` |
| `Design/PageImageIcon.swift` | 130 | Blocked | AppKit `NSBitmapImageRep` + `Paths` (Mac folders) |
| `Design/SavePlaceSheet.swift` | 117 | Blocked | AppKit `NSView` + the shared `Library` database |
| `Design/SpaceColor.swift` | 363 | Blocked | AppKit `NSColor` + `Tokens` |
| `Design/Tokens.swift` | 1975 | Blocked | AppKit `NSSize` + `Tokens`, `Origin` (PasswordStore) |
| `Design/TouchGestures.swift` | 1972 | Blocked | AppKit `NSGestureRecognizer` + `Diagnostics`, `PopupNotice` |

#### `Zigzag/Desk`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `Desk/DeskController.swift` | 1627 | Blocked | AppKit `NSRect` + `SpaceInfo`, `TabManager` |

#### `Zigzag/Developer`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `Developer/DeveloperAddressView.swift` | 80 | Blocked | AppKit `NSImageView` + `Tokens` |
| `Developer/DeveloperBarTools.swift` | 447 | Blocked | AppKit `NSView` + `Signal` (Mac observer), `BrowserWindowController` |
| `Developer/DeveloperState.swift` | 327 | Blocked | AppKit `NSAppearance` + `BrowserWebView`, `ContentBlocker` |
| `Developer/DeveloperTool.swift` | 363 | Blocked | AppKit `NSApp` + `BrowserWindowController`, `DeveloperTools` |
| `Developer/DeveloperTools.swift` | 191 | Blocked | `Signal` + `ContentBlocker` |
| `Developer/DevelopmentSiteSheet.swift` | 47 | Blocked | AppKit `NSView` |
| `Developer/FeatureFlags.swift` | 249 | Blocked | `Signal` + `WindowManager` |
| `Developer/OtherBrowsers.swift` | 33 | Blocked | AppKit `NSWorkspace` |
| `Developer/PageSizeHandle.swift` | 120 | Blocked | AppKit `NSView` + `Tokens` |
| `Developer/PageSizeReadout.swift` | 264 | Blocked | AppKit `NSTextFieldDelegate` + `Tokens` |
| `Developer/PageSizeSheet.swift` | 47 | Blocked | AppKit `NSView` |
| `Developer/PageSizes.swift` | 103 | Blocked | `DeveloperTools` |
| `Developer/PhoneLink.swift` | 101 | Blocked | AppKit `NSImage` + `Tokens` |

#### `Zigzag/Extensions`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `Extensions/AddonsStoreButton.swift` | 21 | Blocked | `WebStoreButton` |
| `Extensions/AppBundledExtensions.swift` | 148 | Blocked | AppKit `NSExtension` + `ExtensionKind`, `ExtensionLoader` |
| `Extensions/BridgeBookmarks.swift` | 304 | Blocked | `Signal` (Mac observer) + `ExtensionHost` |
| `Extensions/BridgeContentScripts.swift` | 97 | Blocked | `ExtensionHost` + `ExtensionStore` |
| `Extensions/BridgeDownloads.swift` | 386 | Blocked | AppKit `NSWorkspace` + `Signal` (Mac observer), `ExtensionHost` |
| `Extensions/BridgeNamespaces.swift` | 2854 | Blocked | macOS-only `IOKit.pwr_mgt` |
| `Extensions/BridgeOmnibox.swift` | 370 | Blocked | AppKit `NSEvent` + `ExtensionHost`, `Tokens` |
| `Extensions/BridgePageCapture.swift` | 298 | Blocked | `ExtensionHost` + `ExtensionStore` |
| `Extensions/BridgeProxy.swift` | 370 | Blocked | extension install store + `ExtensionHost` |
| `Extensions/BridgeUserScripts.swift` | 1043 | Blocked | extension install store + `ExtensionHost` |
| `Extensions/BridgeWebRequest.swift` | 285 | Blocked | AppKit `NSURLAuthenticationMethodHTTPBasic` + `ExtensionHost`, `ExtensionBridge` |
| `Extensions/CRXPackage.swift` | 352 | Portable as-is, adopted | compiles unchanged |
| `Extensions/ChromeUniverse.swift` | 94 | Portable as-is, not adopted | compiles unchanged |
| `Extensions/ExtensionBridge.swift` | 590 | Blocked | `ExtensionHost` + `ExtensionStore` |
| `Extensions/ExtensionCenter.swift` | 120 | Blocked | AppKit `NSEvent` + `Signal`, `ExtensionHost` |
| `Extensions/ExtensionCompatibility.swift` | 642 | Blocked | `ExtensionBridge` + `ExtensionShims` |
| `Extensions/ExtensionHost.swift` | 2750 | Blocked | AppKit `NSRect` + `Signal` (Mac observer), `Signal` |
| `Extensions/ExtensionImport.swift` | 70 | Blocked | `ExtensionStore` + profile (`Profile`) |
| `Extensions/ExtensionInstalls.swift` | 418 | Blocked | extension install store + `ExtensionHost` |
| `Extensions/ExtensionLoader.swift` | 34 | Blocked | `ExtensionLoader` |
| `Extensions/ExtensionOrigin.swift` | 100 | Blocked | `ExtensionStore` + `ExtensionOrigin` |
| `Extensions/ExtensionReport.swift` | 312 | Blocked | `ExtensionStore` + `ExtensionShims` |
| `Extensions/ExtensionSearch.swift` | 109 | Blocked | `Signal` + `ExtensionStore` |
| `Extensions/ExtensionSheet.swift` | 346 | Blocked | AppKit `NSImage` + `ExtensionStore`, profile (`Profile`) |
| `Extensions/ExtensionShortcuts.swift` | 229 | Blocked | AppKit `NSMenu` + `Signal`, `ExtensionHost` |
| `Extensions/ExtensionSidePanel.swift` | 99 | Blocked | AppKit `NSView` + `Tokens` |
| `Extensions/ExtensionStore.swift` | 2606 | Blocked | AppKit `NSApplication` + extension install store, `ExtensionHost` |
| `Extensions/ExtensionStorms.swift` | 342 | Blocked | `ExtensionHost` + `WindowManager` |
| `Extensions/FirefoxManifest.swift` | 70 | Portable as-is, adopted | compiles unchanged |
| `Extensions/NativeAudioOut.swift` | 189 | Blocked | `Diagnostics` + `AudioWork` |
| `Extensions/OldTwitterSolver.swift` | 647 | Blocked | extension install store + `ExtensionHost` |
| `Extensions/SharedSoundGate.swift` | 311 | Blocked | `ExtensionOrigin` + `AudioWork` |
| `Extensions/SystemAudioTap.swift` | 186 | Blocked | `AudioWork` + `SystemAudioTap` |
| `Extensions/WebSocketBridge.swift` | 176 | Blocked | `Origin` (PasswordStore) |
| `Extensions/WebStoreButton.swift` | 131 | Blocked | `ExtensionStore` + `BrowserWindowController` |
| `Extensions/WebStoreOffer.swift` | 194 | Blocked | AppKit `NSImageView` + `Signal` (Mac observer), `ExtensionStore` |
| `Extensions/XPIPackage.swift` | 70 | Portable as-is, adopted | compiles unchanged |

#### `Zigzag/Import`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `Import/ArcImporter.swift` | 739 | Blocked | AppKit `NSCocoaErrorDomain` + profiles (`Profiles`), profile (`Profile`) |
| `Import/BookmarksExport.swift` | 130 | Blocked | profile (`Profile`) + `SpaceInfo` |
| `Import/BookmarksHTML.swift` | 175 | Blocked | `ImportBatch` + `ImportProblem` |
| `Import/CSVImporter.swift` | 117 | Blocked | `ImportBatch` + `ImportProblem` |
| `Import/ChromiumExtensions.swift` | 120 | Blocked | `ChromiumImporter` |
| `Import/ChromiumImporter.swift` | 431 | Blocked | `ImportBatch`/`SQLiteReader` |
| `Import/DataExport.swift` | 231 | Blocked | AppKit `NSOpenPanel` + `TabManager`, `WindowManager` |
| `Import/DiaImporter.swift` | 237 | Blocked | profile (`Profile`) + `SpaceInfo` |
| `Import/FirefoxImporter.swift` | 322 | Blocked | `ImportBatch`/`SQLiteReader` |
| `Import/ImportBatch.swift` | 174 | Blocked | AppKit `NSWorkspace` + `ImportBatch`, `ImportProblem` |
| `Import/ImportCoordinator.swift` | 596 | Blocked | AppKit `NSImage` + profiles (`Profiles`), profile (`Profile`) |
| `Import/ImportExtensionViews.swift` | 208 | Blocked | AppKit `NSView` + `ExtensionStore`, `Reader` |
| `Import/ImportView.swift` | 1212 | Blocked | AppKit `NSView` + `Signal` (Mac observer), `ExtensionStore` |
| `Import/Onboarding.swift` | 2160 | Blocked | AppKit `NSView` + `Signal` (Mac observer), profile (`Profile`) |
| `Import/OrionImporter.swift` | 272 | Blocked | profile (`Profile`) + `HistoryStore` |
| `Import/PageShots.swift` | 120 | Blocked | AppKit `NSImage` + `Signal` |
| `Import/SafariImporter.swift` | 125 | Blocked | `HistoryStore` + `ImportBatch` |
| `Import/SignInImporter.swift` | 341 | Blocked | `ImportBatch`/`SQLiteReader` |
| `Import/WelcomeWindow.swift` | 49 | Blocked | AppKit `NSWindowController` + `Tokens` |
| `Import/ZigzagBackup.swift` | 329 | Blocked | profiles (`Profiles`) + profile (`Profile`) |
| `Import/ZigzagBackupRestore.swift` | 258 | Blocked | profiles (`Profiles`) + profile (`Profile`) |

#### `Zigzag/MCP`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `MCP/AIAppsUse.swift` | 79 | Blocked | `Signal` + `AgentControl` |
| `MCP/AIUseStrip.swift` | 167 | Blocked | AppKit `NSView` + `Tokens`, `FileHeaderView` |
| `MCP/AgentControl.swift` | 411 | Blocked | `Signal` + `WindowManager` |
| `MCP/GivenTabs.swift` | 61 | Blocked | `BrowserWindowController` + `AgentControl` |
| `MCP/Headless.swift` | 444 | Blocked | AppKit `NSApp` + `Signal` (Mac observer), `Signal` |
| `MCP/MCPBrowser.swift` | 568 | Blocked | AppKit `NSUserInterfaceItemIdentifier` + `WindowManager`, `BrowserWindowController` |
| `MCP/MCPEndpoint.swift` | 510 | Portable as-is, not adopted | compiles unchanged |
| `MCP/MCPHTTP.swift` | 266 | Portable as-is, not adopted | compiles unchanged |
| `MCP/MCPJSON.swift` | 107 | Portable as-is, not adopted | compiles unchanged |
| `MCP/MCPKeys.swift` | 213 | Blocked | AppKit `NSEvent` + `MCPPageScript`, `MCPKeyPress` |
| `MCP/MCPPageScript.swift` | 1397 | Blocked | `MCPPageScript` |
| `MCP/MCPServer.swift` | 296 | Portable as-is, not adopted | compiles unchanged |
| `MCP/MCPService.swift` | 202 | Blocked | AppKit `NSLog` + `Signal`, `Paths` (Mac folders) |
| `MCP/MCPSetup.swift` | 25 | Portable as-is, not adopted | compiles unchanged |
| `MCP/MCPSnapshot.swift` | 292 | Blocked | `MCPTarget` |
| `MCP/MCPTools.swift` | 454 | Blocked | `AIAppsUse` + `MCPKeyPress` |
| `MCP/MCPUpload.swift` | 221 | Blocked | `Paths` (Mac folders) + `BrowserWindowController` |
| `MCP/MCPWait.swift` | 163 | Blocked | `MCPPageScript` |
| `MCP/SignInCard.swift` | 313 | Blocked | AppKit `NSImageView` + `BrowserWindowController`, `Tokens` |
| `MCP/SignInGrants.swift` | 427 | Blocked | AppKit `NSApp` + `Signal`, profiles (`Profiles`) |

#### `Zigzag/Passwords`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `Passwords/Autofill.swift` | 1413 | Blocked | AppKit `NSRect` + profiles (`Profiles`), profile (`Profile`) |
| `Passwords/ContactCard.swift` | 65 | Blocked | 'unifiedMeContactWithKeys(toFetch:)' is unavailable in iOS |
| `Passwords/PasswordCapture.swift` | 918 | Blocked | `Signal` (Mac observer) + extension install store |
| `Passwords/PasswordGenerator.swift` | 146 | Portable as-is, adopted | compiles unchanged |
| `Passwords/PasswordHealth.swift` | 42 | Blocked | `Origin` (PasswordStore) |
| `Passwords/PasswordStore.swift` | 485 | Blocked | AppKit `NSWorkspace` + `Origin` (PasswordStore) |
| `Passwords/PasswordsWindow.swift` | 1234 | Blocked | AppKit `NSWindowController` + `Signal` (Mac observer), `WindowManager` |
| `Passwords/PublicSuffix.swift` | 50 | Portable as-is, adopted | compiles unchanged |
| `Passwords/SavePasswordPrompt.swift` | 327 | Blocked | AppKit `NSWindow` + `Signal` (Mac observer), `WindowManager` |
| `Passwords/SecretString.swift` | 39 | Portable as-is, adopted | compiles unchanged |
| `Passwords/SystemPasswords.swift` | 925 | Blocked | AppKit `NSTextFieldDelegate` + profiles (`Profiles`), `BrowserWebView` |

#### `Zigzag/Profiles`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `Profiles/Profile.swift` | 309 | Blocked | extension install store + `ExtensionHost` |
| `Profiles/ProfileDirectory.swift` | 271 | Blocked | profile (`Profile`) + `SpaceInfo` |
| `Profiles/ProfileSheets.swift` | 257 | Blocked | AppKit `NSView` + profiles (`Profiles`), profile (`Profile`) |

#### `Zigzag/Session`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `Session/TabStateCache.swift` | 28 | Portable as-is, adopted | compiles unchanged |
| `Session/WindowManager.swift` | 987 | Blocked | AppKit `NSWindow` + `Signal`, `Paths` (Mac folders) |

#### `Zigzag/Settings`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `Settings/DownloadRuleSheet.swift` | 730 | Blocked | AppKit `NSView` + `Paths` (Mac folders), `DownloadRule` |
| `Settings/KeptCookiesSheet.swift` | 17 | Blocked | AppKit `NSView` + `KeptCookies` |
| `Settings/SettingsPage.swift` | 101 | Blocked | AppKit `NSApp` + `WindowManager`, `BrowserWindowController` |
| `Settings/SettingsView.swift` | 6958 | Blocked | AppKit `NSView` + `Signal` (Mac observer), extension install store |
| `Settings/Shortcuts.swift` | 363 | Blocked | AppKit `NSEvent` + `Signal`, `BrowserWindowController` |
| `Settings/SiteData.swift` | 320 | Blocked | `SessionCookies` + `WebsiteData` |
| `Settings/SiteDataBench.swift` | 106 | Blocked | AppKit `NSPoint` |
| `Settings/SiteDataList.swift` | 583 | Blocked | AppKit `NSView` + `FaviconStore`, `Tokens` |
| `Settings/SiteRouteRow.swift` | 293 | Blocked | AppKit `NSTextFieldDelegate` + `SpaceInfo`, `Tokens` |
| `Settings/SiteRouteSheet.swift` | 165 | Blocked | AppKit `NSView` + `Tokens`, the shared `Library` database |
| `Settings/SiteSearchSheet.swift` | 61 | Blocked | AppKit `NSView` + `Tokens`, `Tab` |

#### `Zigzag/Sidebar`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `Sidebar/AttentionEdge.swift` | 72 | Blocked | AppKit `NSView` + `Tokens` |
| `Sidebar/CaptureToggle.swift` | 14 | Portable as-is, adopted | compiles unchanged |
| `Sidebar/EdgeHoverRouting.swift` | 15 | Portable as-is, adopted | compiles unchanged |
| `Sidebar/EdgeSidebar.swift` | 1326 | Blocked | AppKit `NSRect` + `Signal` (Mac observer), profiles (`Profiles`) |
| `Sidebar/FaviconView.swift` | 591 | Blocked | AppKit `NSView` + `Tokens` |
| `Sidebar/FavoritesView.swift` | 1061 | Blocked | AppKit `NSView` + `Signal` (Mac observer), `TabManager` |
| `Sidebar/LiveFeed.swift` | 449 | Portable as-is, adopted | compiles unchanged |
| `Sidebar/LiveFolderSheet.swift` | 415 | Blocked | AppKit `NSImage` + `Signal` (Mac observer), `BrowserWindowController` |
| `Sidebar/LiveFolders.swift` | 510 | Blocked | `Signal` + `Paths` (Mac folders) |
| `Sidebar/NowPlaying.swift` | 187 | Blocked | AppKit `NSRect` + `Tokens`, `Tab` |
| `Sidebar/NumberHints.swift` | 323 | Blocked | AppKit `NSEvent` + `BrowserWindowController`, `Tokens` |
| `Sidebar/PinnedPlace.swift` | 388 | Blocked | `BookmarkFolder` |
| `Sidebar/SidebarDrop.swift` | 645 | Blocked | AppKit `NSRect` + `BookmarkFolder` |
| `Sidebar/SidebarListView.swift` | 2889 | Blocked | AppKit `NSView` + `Signal` (Mac observer), `TabManager` |
| `Sidebar/SidebarMenus.swift` | 1050 | Blocked | AppKit `NSMenu` + `SpaceInfo`, `BrowserWindowController` |
| `Sidebar/SidebarRows.swift` | 2352 | Blocked | AppKit `NSPoint` + `Signal` (Mac observer), `TabManager` |
| `Sidebar/SidebarView.swift` | 3538 | Blocked | AppKit `NSView` + `Signal` (Mac observer), `SpaceInfo` |
| `Sidebar/SpaceEditor.swift` | 2376 | Blocked | AppKit `NSView` + profile (`Profile`), `SpaceInfo` |
| `Sidebar/TabPreview.swift` | 331 | Blocked | AppKit `NSView` + `Signal` (Mac observer), `BrowserWindowController` |
| `Sidebar/UpdateCard.swift` | 419 | Blocked | AppKit `NSImageView` + `Tokens` |

#### `Zigzag/Support`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `Support/Cookieless.swift` | 24 | Portable as-is, adopted | compiles unchanged |
| `Support/CrashReports.swift` | 71 | Blocked | `Paths` (Mac folders) + `Diagnostics` |
| `Support/DevDefaults.swift` | 139 | Blocked | `DevDefaults` + the shared `Library` database |
| `Support/Diagnostics.swift` | 166 | Blocked | `Diagnostics` + `CrashReports` |
| `Support/Freezes.swift` | 322 | Blocked | AppKit `NSApplication` + `Paths` (Mac folders), `WindowManager` |
| `Support/HelperProbe.swift` | 35 | Blocked | macOS-only `NSXPCConnection` + `PictureService` |
| `Support/MainThreadStack.swift` | 239 | Portable as-is, not adopted | compiles unchanged |
| `Support/Paths.swift` | 192 | Blocked | `Paths` (Mac folders) + profiles (`Profiles`) |
| `Support/PseudoLocale.swift` | 154 | Blocked | external macro implementation type 'SwiftMacros.TaskLocalMacro' could not be found for macro 'TaskLocal()'; plugin for module 'SwiftMacros' not found |
| `Support/SaveFailure.swift` | 33 | Portable as-is, adopted | compiles unchanged |
| `Support/Signal.swift` | 97 | Blocked | `Signal` (Mac observer) + `Signal` |
| `Support/Words.swift` | 51 | Portable as-is, adopted | compiles unchanged |

#### `Zigzag/Switcher`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `Switcher/ReadyPictures.swift` | 152 | Blocked | AppKit `NSImage` + `Tokens` |
| `Switcher/SpaceSwitcher.swift` | 302 | Blocked | AppKit `NSImageView` + `SpaceInfo`, `BrowserWindowController` |
| `Switcher/TabSwitcher.swift` | 643 | Blocked | AppKit `NSImage` + `BrowserWindowController`, `Tokens` |

#### `Zigzag/Sync`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `Sync/ICloudSync.swift` | 1693 | Blocked | AppKit `NSWorkspace` + `Signal` (Mac observer), `Signal` |
| `Sync/SyncChoices.swift` | 163 | Blocked | `SyncLibrary` |
| `Sync/SyncExtensions.swift` | 152 | Blocked | `ExtensionStore` + `ExtensionKind` |
| `Sync/SyncExtensionsHost.swift` | 264 | Blocked | AppKit `NSWindow` + `ExtensionStore`, profiles (`Profiles`) |
| `Sync/SyncMapping.swift` | 604 | Blocked | profile (`Profile`) + `SpaceInfo` |
| `Sync/SyncMerge.swift` | 272 | Blocked | `TabManager` |
| `Sync/SyncOpenTabs.swift` | 349 | Blocked | `TabManager` |
| `Sync/SyncRecords.swift` | 572 | Blocked | profile (`Profile`) + `SpaceInfo` |
| `Sync/SyncSession.swift` | 1086 | Blocked | profile (`Profile`) |
| `Sync/SyncSettingsRows.swift` | 378 | Blocked | AppKit `NSStackView` + `Signal` (Mac observer), `Tokens` |
| `Sync/SyncTabsHost.swift` | 342 | Blocked | `Signal` + `TabManager` |

#### `Zigzag/Tabs`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `Tabs/LoadTimings.swift` | 175 | Blocked | AppKit `NSURLErrorCancelled` + `Diagnostics` |
| `Tabs/PageState.swift` | 290 | Blocked | `BrowserWebView` |
| `Tabs/SiteRoutes.swift` | 381 | Blocked | profiles (`Profiles`) + `SpaceInfo` |
| `Tabs/Tab.swift` | 3726 | Blocked | AppKit `NSWindow` + `Signal` (Mac observer), `Signal` |
| `Tabs/TabArchive.swift` | 211 | Blocked | `Paths` (Mac folders) + `TabManager` |
| `Tabs/TabManager.swift` | 2997 | Blocked | `Signal` (Mac observer) + `Signal` |
| `Tabs/TabSleep.swift` | 361 | Blocked | `WindowManager` + `ContentBlocker` |
| `Tabs/TabStore.swift` | 250 | Blocked | `Signal` (Mac observer) + `TabManager` |
| `Tabs/TabTree.swift` | 364 | Portable as-is, adopted | compiles unchanged |
| `Tabs/TileLayout.swift` | 812 | Blocked | `TabManager` |

#### `Zigzag/Web`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `Web/AdFilters.swift` | 739 | Blocked | `Paths` (Mac folders) |
| `Web/ArchivePage.swift` | 290 | Blocked | AppKit `NSApp` + `WindowManager`, `BrowserWindowController` |
| `Web/AutoPictureInPicture.swift` | 306 | Blocked | AppKit `NSApplication` + `BrowserWindowController`, `Tab` |
| `Web/BlockedScriptStandIns.swift` | 128 | Portable as-is, adopted | compiles unchanged |
| `Web/BrowserWebView.swift` | 810 | Blocked | AppKit `NSEvent` + `WindowManager`, `BrowserWindowController` |
| `Web/CSVHTML.swift` | 120 | Blocked | `MarkdownHTML` (Markdown package) |
| `Web/CapturePreview.swift` | 404 | Blocked | AppKit `NSImage` + `BrowserWindowController`, `Toast` |
| `Web/CertificateDetails.swift` | 191 | Blocked | AppKit `NSURLAuthenticationMethodServerTrust` |
| `Web/CleanLink.swift` | 73 | Blocked | AppKit `NSPasteboard` |
| `Web/ClientCertificates.swift` | 272 | Blocked | AppKit `NSURLErrorNetworkConnectionLost` + profiles (`Profiles`), `Diagnostics` |
| `Web/CodeHTML.swift` | 453 | Portable as-is, adopted | compiles unchanged |
| `Web/ContentBlocker.swift` | 295 | Blocked | `Signal` + extension install store |
| `Web/CookieBanners.swift` | 459 | Blocked | `Signal` + `ContentBlocker` |
| `Web/DarkPages.swift` | 889 | Blocked | AppKit `NSApp` + `Signal`, `BrowserWebView` |
| `Web/DarkReaderFixes.swift` | 212 | Portable as-is, adopted | compiles unchanged |
| `Web/DarkSeen.swift` | 134 | Blocked | `Paths` (Mac folders) + profiles (`Profiles`) |
| `Web/DownloadHandoff.swift` | 744 | Blocked | AppKit `NSWindow` + `Signal`, `Paths` (Mac folders) |
| `Web/DownloadManager.swift` | 1339 | Blocked | AppKit `NSWindow` + `Signal` (Mac observer), `Signal` |
| `Web/DownloadPlace.swift` | 97 | Blocked | AppKit `NSImage` + `Signal` |
| `Web/DownloadPolicy.swift` | 133 | Blocked | `Toast` + `SiteOrigin` |
| `Web/DownloadRules.swift` | 1318 | Blocked | `Signal` + `Paths` (Mac folders) |
| `Web/ErrorPage.swift` | 719 | Blocked | AppKit `NSURLErrorServerCertificateUntrusted` + `PageStyle`, `ExtensionOrigin` |
| `Web/ExternalLinks.swift` | 339 | Blocked | AppKit `NSWorkspace` + `WindowManager`, `BrowserWindowController` |
| `Web/FaviconStore.swift` | 802 | Blocked | AppKit `NSImage` + `Signal`, `Paths` (Mac folders) |
| `Web/FileHeader.swift` | 195 | Blocked | AppKit `NSView` + `Tokens`, `FileHeaderView` |
| `Web/FilePage.swift` | 529 | Blocked | `BrowserWebView` + `MarkdownHTML` (Markdown package) |
| `Web/FilePages.swift` | 66 | Blocked | `FilePage` |
| `Web/FindMarks.swift` | 783 | Blocked | AppKit `NSColor` |
| `Web/FolderPage.swift` | 337 | Blocked | AppKit `NSImage` + `MarkdownHTML` (Markdown package), `PageStyle` |
| `Web/FramePacing.swift` | 500 | Blocked | AppKit `NSProcessInfoPowerStateDidChange` + `Paths` (Mac folders) |
| `Web/HandoffNotice.swift` | 47 | Blocked | `DownloadRule` |
| `Web/HistoryClusters.swift` | 142 | Blocked | `HistoryStore` + `HistoryEntry` |
| `Web/HistoryPage.swift` | 1051 | Blocked | AppKit `NSImage` + profiles (`Profiles`), profile (`Profile`) |
| `Web/HistorySearch.swift` | 70 | Blocked | `HistoryEntry` |
| `Web/HistoryStore.swift` | 667 | Blocked | profiles (`Profiles`) + profile (`Profile`) |
| `Web/IMECommit.swift` | 99 | Blocked | macOS-only `Carbon` |
| `Web/JSONHTML.swift` | 258 | Portable as-is, adopted | compiles unchanged |
| `Web/KeptCookies.swift` | 204 | Blocked | `Signal` + profiles (`Profiles`) |
| `Web/LivePermissions.swift` | 247 | Blocked | `Signal` (Mac observer) + `WindowManager` |
| `Web/LocalReceiverShim.swift` | 819 | Blocked | `PageCalls` + `SiteOrigin` |
| `Web/LocalReceivers.swift` | 382 | Blocked | `SitePermissions` + `Origin` (PasswordStore) |
| `Web/MarkdownHTML.swift` | 405 | Blocked | macOS-only `Markdown` |
| `Web/NetworkChanges.swift` | 110 | Blocked | profiles (`Profiles`) + `WindowManager` |
| `Web/NoticeCard.swift` | 324 | Blocked | AppKit `NSRect` + `Signal` (Mac observer), `Tokens` |
| `Web/OpenInZigzag.swift` | 91 | Blocked | `BrowserWindowController` + `Tab` |
| `Web/OwnScripts.swift` | 111 | Portable as-is, adopted | compiles unchanged |
| `Web/PDFPagesView.swift` | 1382 | Blocked | AppKit `NSLocationInRange` + `Tokens` |
| `Web/PDFViewer.swift` | 901 | Blocked | AppKit `NSView` + `Signal` (Mac observer), profile (`Profile`) |
| `Web/PageCapture.swift` | 1220 | Blocked | AppKit `NSPoint` + `BrowserWindowController`, `AppDelegate` |
| `Web/PageDialogSheet.swift` | 502 | Blocked | AppKit `NSView` + `Signal` (Mac observer), `Tokens` |
| `Web/PageDialogs.swift` | 617 | Blocked | AppKit `NSWindow` + `Signal`, profiles (`Profiles`) |
| `Web/PageFind.swift` | 124 | Portable, guard, adopted | `import AppKit` under `#if canImport(AppKit)` |
| `Web/PageFullScreen.swift` | 188 | Blocked | AppKit `NSEvent` + `Signal`, `BrowserWindowController` |
| `Web/PageHolder.swift` | 458 | Blocked | AppKit `NSView` + `BrowserWindowController`, `BrowserWebView` |
| `Web/PageLocation.swift` | 280 | Blocked | `PageGuard` + the shared `Library` database |
| `Web/PagePrinting.swift` | 94 | Blocked | AppKit `NSPrintInfo` |
| `Web/PageScreenshot.swift` | 502 | Blocked | AppKit `NSView` + `Tab` |
| `Web/PageTextChecking.swift` | 74 | Blocked | AppKit `NSSpellChecker` |
| `Web/PageTranslator.swift` | 1157 | Blocked | AppKit `NSView` + `Signal`, `Toast` |
| `Web/PageVideos.swift` | 420 | Blocked | `Signal` + `PageCalls` |
| `Web/PageWindowFrame.swift` | 29 | Blocked | AppKit `NSRect` |
| `Web/Passkeys.swift` | 498 | Blocked | `Signal` + profile (`Profile`) |
| `Web/PendingQuestions.swift` | 54 | Blocked | `Signal` |
| `Web/PermissionPolicy.swift` | 80 | Portable as-is, adopted | compiles unchanged |
| `Web/PermissionToast.swift` | 37 | Blocked | `WindowManager` + `Toast` |
| `Web/PopupNotice.swift` | 378 | Blocked | AppKit `NSApp` + `BrowserWindowController`, `Diagnostics` |
| `Web/PopupWindowController.swift` | 1219 | Blocked | AppKit `NSWindowController` + profiles (`Profiles`), profile (`Profile`) |
| `Web/ProgressThrottle.swift` | 84 | Portable as-is, adopted | compiles unchanged |
| `Web/ProxyCheck.swift` | 113 | Blocked | `BridgeProxy` |
| `Web/QuickLookPage.swift` | 574 | Blocked | macOS-only `QuickLookUI` |
| `Web/Reader.swift` | 1277 | Blocked | AppKit `NSImage` + `Signal` (Mac observer), `SpaceInfo` |
| `Web/SafePDF.swift` | 491 | Blocked | AppKit `NSXPCConnection` + `Diagnostics` |
| `Web/SafePictures.swift` | 269 | Blocked | AppKit `NSImage` + `PictureService` |
| `Web/SessionCookies.swift` | 748 | Blocked | profiles (`Profiles`) + profile (`Profile`) |
| `Web/SiteBoosts.swift` | 731 | Blocked | AppKit `NSEvent` + `Signal` (Mac observer), `Signal` |
| `Web/SiteIcons.swift` | 110 | Blocked | AppKit `NSImage` + `WindowManager`, `ContentBlocker` |
| `Web/SiteJavaScript.swift` | 125 | Blocked | `ContentBlocker` + `Diagnostics` |
| `Web/SitePermissions.swift` | 1699 | Blocked | AppKit `NSWindow` + `Signal` (Mac observer), `Signal` |
| `Web/SiteUserAgents.swift` | 183 | Blocked | AppKit `NSView` + `ContentBlocker`, `Diagnostics` |
| `Web/StrictTransport.swift` | 289 | Blocked | `Paths` (Mac folders) + profiles (`Profiles`) |
| `Web/SwipeNavigation.swift` | 2303 | Blocked | AppKit `NSPoint` + `BrowserWebView`, `FaviconStore` |
| `Web/ViewportPage.swift` | 216 | Blocked | AppKit `NSColor` + `SpaceInfo`, `HistoryPage` |
| `Web/WebKitSetup.swift` | 688 | Blocked | profile (`Profile`) + `BrowserWindowController` |
| `Web/WebNotifications.swift` | 623 | Blocked | AppKit `NSApp` + `WindowManager`, `BrowserWebView` |
| `Web/WebRTCProtection.swift` | 343 | Blocked | `WindowManager` + `BrowserWebView` |
| `Web/WebsiteData.swift` | 69 | Blocked | `KeptCookies` + `SessionCookies` |
| `Web/WheelGlide.swift` | 154 | Blocked | AppKit `NSView` |

#### `Zigzag/WebApps`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `WebApps/WebApp.swift` | 323 | Blocked | AppKit `NSWorkspace` + `Signal`, `Paths` (Mac folders) |
| `WebApps/WebAppBundle.swift` | 203 | Blocked | macOS-only `CoreServices` |
| `WebApps/WebAppIcon.swift` | 358 | Blocked | AppKit `NSColor` + `Tab` |
| `WebApps/WebAppInstallSheet.swift` | 115 | Blocked | AppKit `NSWorkspace` + `BrowserWindowController`, `Toast` |
| `WebApps/WebAppMenuBar.swift` | 90 | Blocked | AppKit `NSMenu` |
| `WebApps/WebAppWindowController.swift` | 712 | Blocked | AppKit `NSWindowController` + `Signal` (Mac observer), `Signal` |

#### `Zigzag/Window`

| File | Lines | Verdict | Why |
|---|---:|---|---|
| `Window/AddressDrop.swift` | 87 | Blocked | AppKit `NSDraggingInfo` + `Tokens`, `SearchEngine` |
| `Window/BlankPageView.swift` | 176 | Blocked | AppKit `NSView` + `SpaceInfo`, `HistoryPage` |
| `Window/BrowserActions.swift` | 1229 | Blocked | AppKit `NSMenuItemValidation` + profiles (`Profiles`), profile (`Profile`) |
| `Window/BrowserRootView.swift` | 4130 | Blocked | AppKit `NSView` + `Signal` (Mac observer), `SpaceInfo` |
| `Window/BrowserWindow.swift` | 940 | Blocked | AppKit `NSMenu` + `BrowserWindowController`, `Tokens` |
| `Window/BrowserWindowController.swift` | 5294 | Blocked | AppKit `NSWindowController` + `Signal` (Mac observer), extension install store |
| `Window/CertificatePage.swift` | 295 | Blocked | AppKit `NSView` + `Tokens` |
| `Window/DownloadsPanel.swift` | 793 | Blocked | AppKit `NSDraggingSource` + `Signal` (Mac observer), `BrowserWindowController` |
| `Window/EmptyPage.swift` | 220 | Blocked | AppKit `NSColor` + `Paths` (Mac folders), `SpaceInfo` |
| `Window/EnergyWatch.swift` | 300 | Blocked | AppKit `NSMenu` + `ExtensionHost`, `TabManager` |
| `Window/FindBar.swift` | 1366 | Blocked | AppKit `NSTextField` + `Signal` (Mac observer), `BrowserWindowController` |
| `Window/GuidedTour.swift` | 904 | Blocked | AppKit `NSView` + `Signal` (Mac observer), `BrowserWindowController` |
| `Window/InPageMini.swift` | 130 | Blocked | AppKit `NSEvent` + `BrowserWindowController`, `Tab` |
| `Window/KeepOnTop.swift` | 68 | Blocked | AppKit `NSWindow` |
| `Window/LinkStatus.swift` | 143 | Blocked | AppKit `NSView` + `Tokens` |
| `Window/MiniLinkWake.swift` | 314 | Blocked | AppKit `NSWorkspace` + `WindowManager`, `Diagnostics` |
| `Window/MiniPlayer.swift` | 1961 | Blocked | AppKit `NSApp` + `Signal` (Mac observer), `WindowManager` |
| `Window/MiniPlayerLayout.swift` | 573 | Blocked | AppKit `NSRect` |
| `Window/MiniQuickOpen.swift` | 182 | Blocked | AppKit `NSWindowController` + profiles (`Profiles`), profile (`Profile`) |
| `Window/MiniWindowController.swift` | 2923 | Blocked | AppKit `NSRect` + `Signal` (Mac observer), `Signal` |
| `Window/NewTabNote.swift` | 264 | Blocked | AppKit `NSRect` + `Signal` (Mac observer), `BrowserWindowController` |
| `Window/PageBar.swift` | 81 | Blocked | AppKit `NSColor` + `Tokens`, `Tab` |
| `Window/PageCardView.swift` | 1523 | Blocked | AppKit `NSView` + `Signal` (Mac observer), `BrowserWebView` |
| `Window/PaneDrag.swift` | 180 | Blocked | AppKit `NSPoint` + `BrowserWindowController`, `Tokens` |
| `Window/PaneHeader.swift` | 635 | Blocked | AppKit `NSView` + `Signal` (Mac observer), `BrowserWindowController` |
| `Window/PromptHost.swift` | 165 | Blocked | AppKit `NSWindow` + `Signal` (Mac observer), `WindowManager` |
| `Window/SidebarUndo.swift` | 425 | Blocked | AppKit `NSText` + profiles (`Profiles`), `TabManager` |
| `Window/SiteExtensions.swift` | 656 | Blocked | AppKit `NSRect` + `Tokens` |
| `Window/SitePanel.swift` | 2995 | Blocked | AppKit `NSWindow` + `Signal` (Mac observer), `Signal` |
| `Window/SiteStyleSheet.swift` | 67 | Blocked | AppKit `NSTextField` + `BrowserWindowController`, `Tokens` |
| `Window/SpaceFrameView.swift` | 773 | Blocked | AppKit `NSColor` + `SpaceInfo`, `Tokens` |
| `Window/TopBarView.swift` | 433 | Blocked | AppKit `NSView` + `Tokens` |
| `Window/TourDemo.swift` | 274 | Blocked | AppKit `NSView` + `BrowserWindowController`, `Tokens` |
| `Window/Tutorial.swift` | 242 | Blocked | AppKit `NSRect` + `Signal`, `BrowserWindowController` |
| `Window/WhatsNew.swift` | 847 | Blocked | AppKit `NSColor` + `Signal` (Mac observer), `TabManager` |

