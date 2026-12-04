# The iOS tests

The proof of concept's tests run inside the app, as `ZigzagTests` runs inside `Zigzag`. They cover the
platform-neutral parts of the iOS shell — tabs, the address bar, search, downloads and the small library store —
and deliberately stay away from anything that needs WebKit, a window or a network.

## What is covered

| File | What it proves |
|---|---|
| `ZigzagIOSTests/BrowserModelTests.swift` | A new tab is selected; closing the selected tab picks the next (and the one before it when it was last); closing the only tab leaves a fresh one; next/previous wrap at both ends; the address bar does not overwrite what is being typed; Return loads an address and searches a phrase; find reaches the selected page; a page's state change lands in its tab. |
| `ZigzagIOSTests/DownloadsModelTests.swift` | Unique names (`file.torrent`, `file 2.torrent`, `file 3.torrent`) and names without an extension; begin, progress, finish, fail, cancel and remove transitions; a finished file is only shareable while it still exists; cancelling deletes the file. |
| `ZigzagIOSTests/SearchEngineTests.swift` | Every engine builds an HTTPS URL whose `q` gives the query back unchanged; each engine uses its own host and path; the stored engine defaults to DuckDuckGo and ignores a value it doesn't know. |
| `ZigzagIOSTests/AddressAndLibraryTests.swift` | Address parsing (scheme, bare host, phrase, empty) and the library store's bookmark and history rules. |
| `ZigzagIOSTests/ChromeTests.swift` | Address suggestions (title/host/address matches, bookmarks before history, the limit), the plain-language failure copy, and tab selection and reordering. |
| `ZigzagIOSTests/LibraryTests.swift` | Folder membership, unique names, rename/delete keeping bookmarks, JSON round-trips and the upgrade from a flat library; bookmarks HTML import/export; history grouping, search and the 500-page cap. |
| `ZigzagIOSTests/HandoffTests.swift` | Every handoff kind's iOS route and honest limit, `NSUserActivity` for a web page, and the send-to-Mac queue's states. |
| `ZigzagIOSTests/WebEngineTests.swift` | The pure web decisions: scheme routing, failure sentences, zoom clamping, the private data store choice, and content-rule JSON validity. WebKit itself is not exercised. |
| `ZigzagIOSTests/FakeWebPage.swift` | Not a test: the `WebPage` stand-in every model test drives. It records loads, back/forward, reload, stop, find and content rules, and delivers `onStateChange` when a test calls `fire()`. |

## What is deliberately not covered

- **WebKit.** `WKWebPage`, `WKWebView`, navigation delegates, content-rule compilation and `WKDownload` are the
  platform. A unit test that loads pages mostly tests WebKit. They are exercised by hand in the simulator, not here.
- **SwiftUI and sheets.** `RootView`, the browser bar, the Library and Settings sheets, the share sheet, focus and
  animations have no test target in the PoC. There is no UI-test target.
- **The network and a clock.** No test fetches anything, waits, or depends on `Date()` changing behaviour. History
  tests pass their own dates; downloads use a temporary folder per test.
- **Persistence across launches.** The store's JSON is exercised, not the app's real container or a second process.
- **Device behaviour.** Orientation, safe areas, iPad layout, background downloads and PiP need a running app.

## The deterministic recipe

- No network: every page a model test uses is `FakeWebPage`.
- No `WKWebView` navigation: the real page is never asked to do anything. (One note for honesty: `BrowserModel`'s
  initializer builds its first page before a test can install `makePage`; the test helper replaces that tab
  immediately, so no load happens through it. An injectable initializer would remove even that allocation.)
- No sleeps or polling: `FakeWebPage.fire()` calls `onStateChange` synchronously, so a state change is observed
  before the next line runs.
- No shared scratch state: each test makes its own model, and downloads make a temporary folder named with a UUID.
  Tests pass in any order and repeatedly in the same process.

## Running them

```sh
scripts/ios-test.sh
```

That regenerates the project when `xcodegen` is on `PATH`, picks the first available iPhone simulator, and runs
`xcodebuild test`. With no simulator runtime installed it exits 2 and says to install one in
Xcode › Settings › Platforms.

To check that the tests build without running them — the gate on a machine with no runtime:

```sh
xcodebuild -project ZigzagIOS.xcodeproj -scheme ZigzagIOS -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath build/ios \
  CODE_SIGNING_ALLOWED=NO build-for-testing
```

CI (`.github/workflows/ios-poc.yml`) does that build first, then runs `test-without-building` on the first iPhone
simulator it finds, and uploads the result bundle when something fails. It is `workflow_dispatch`-only: the iOS
branch is opt-in and has no `push` or `pull_request` trigger until the port leaves the PoC stage.
