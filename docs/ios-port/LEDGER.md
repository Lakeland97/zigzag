# iOS port ledger

Resume point: merge the slice branches below into `ios-poc`, rebuild, then widen the shared set.

| Slice | Branch | Directory | State |
|---|---|---|---|
| skeleton | `ios-poc` | whole tree | **done**, builds for iphonesimulator |
| web engine | `ios-web` | `ZigzagIOS/Web/` | **merged**, builds |
| chrome | `ios-chrome` | `ZigzagIOS/Chrome/` | **merged**, builds |
| library | `ios-library` | `ZigzagIOS/Library/` | **merged**, builds |
| shared core | `ios-shared` | `project.yml`, `docs/ios-port/SHARED.md` | **merged**, 25 shared paths, builds |
| handoff | `ios-handoff` | `ZigzagIOS/Handoff/`, `docs/ios-port/MATRIX.md` | **merged**, builds |
| tests/CI | `ios-tests` | `ZigzagIOSTests/`, `.github/workflows/ios-poc.yml` | dispatched |

## Status

**Runs.** `scripts/ios-run.sh` launches the app on an iPhone 18 Pro simulator (iOS 27.2), loads a real page and
takes `docs/ios-port/running.png`. `scripts/ios-test.sh` passes 80 tests in 15 suites.

## Run policy

Running the simulator is a **single pass at the end**, not per slice and not per merge. Building is the per-slice
gate; launching is the integration gate, after every slice is merged and the whole app compiles. A boot spent on a
half-built app is a boot wasted, and six slices each booting one would cost more than the answer is worth.

Human gates (cannot be closed here):

1. An iOS simulator runtime or a device, to run rather than build. `xcodebuild -downloadPlatform iOS` was started.
2. An Apple Developer team for device signing and TestFlight.
3. App Store review decisions for a browser that shares WebKit but not Safari's extension model.
4. Whether the port earns its maintenance cost: every shared Mac file needs a cross-patch check.

Rules that keep this cheap on `main`: additive only, no Mac file moved, at most one-line import guards, all recorded in `SHARED.md`.
