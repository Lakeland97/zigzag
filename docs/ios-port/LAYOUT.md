# The two layout features are browser features

Bottom bar, sidebar edge, sidebar order and compact/rail sidebar are **not phone features**. Each is a real browser
setting that happens to matter more on a small screen. This note fixes the intended shape, because building them as
iOS-only enums would make the abstraction impossible to recover later.

## The features, named for a browser

| Setting | What it means | Why it exists on a Mac too |
|---|---|---|
| `barPlacement` top / bottom | Where the address bar and its actions sit | A bottom bar is reachable on a large display trackpad-less; Safari and Arc both moved it for touch and for wide windows |
| `sidebarEdge` leading / trailing | Which side of the window the sidebar is on | Mainline already has **Move Sidebar to Right** (`BrowserActions.toggleSidebarSide`, View menu); the iOS port hard-codes leading |
| `sidebarOrder` top-down / bottom-up | Which end the list starts from | Same layout inverted; on a tall window the near end should be where the pointer or thumb is |
| `sidebarStyle` full / compact | The column, or a rail that opens into a pill | Mainline already collapses the sidebar (Hide Sidebar, ⌃S); a rail is that, without losing the tab list |

## Where the shared types must live

The four types are currently in `ZigzagIOS/Chrome/ChromeLayoutSettings.swift` with `IOS.`-prefixed `UserDefaults`
keys and an `EnvironmentValues` extension. That is the **right shape in the wrong place**: a Mac sidebar that used a
second copy would drift exactly as the two `SidebarEdge` enums did during the port.

The move, once the port is accepted:

1. A `Zigzag/Layout/` file holding `BarPlacement`, `SidebarEdge`, `SidebarOrder`, `SidebarStyle` with **no** view
   imports — `CaseIterable`, `String`, `title`, and the stored-choice accessors taking a `UserDefaults` parameter
   rather than reading `.standard` from inside.
2. The mainline sidebar reads `SidebarEdge` from that file and `Move Sidebar to Right` becomes a setter on the same
   enum, so the menu item and the iOS setting mean one thing.
3. The iOS shell keeps the `EnvironmentValues` extension, because that is SwiftUI plumbing, not the model.
4. Mainline's "Hide Sidebar" stays a separate concept from `sidebarStyle: .compact`: hidden and railed are different
   states, and collapsing to a rail is not the same action as hiding.

## What mainline already has, so this is not invented

- `BrowserActions.toggleSidebarSide` and the View item "Move Sidebar to Right" — the edge, already real.
- `C.toggleBrowserSidebar` ("Hide Sidebar", ⌃S) — collapsing, already real.
- The sidebar's spaces row and its colour dots — the space selector's source of truth.
- `Tokens.Sidebar.edge` — the inset constant the rail's geometry mirrors in numbers.

## What this means for the port's review

The iOS files are a **proof** that the shape works on a small screen. They do not claim the layout model belongs to
iOS. A reviewer should read `ChromeLayoutSettings.swift` as the extraction candidate, not as platform-specific code.
