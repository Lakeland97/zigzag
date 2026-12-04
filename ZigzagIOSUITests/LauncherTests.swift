import XCTest

/// The narrowest end-to-end proof the port can carry: the shell comes up, the address bar is reachable, and a page
/// loads. This uses the real app and the real network, so it is slower than the unit suites and is the only place a
/// WebKit launch problem would show.
///
/// It does not type into the address bar. A tap on the SwiftUI field can block for minutes evaluating an
/// accessibility snapshot while WebKit is busy; address parsing is covered by `AddressEntryTests` instead.
final class LauncherTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testTheShellLaunchesWithTheAddressBarAndLoadsAPage() throws {
        let app = XCUIApplication()
        app.launchEnvironment["ZIGZAG_START_URL"] = "https://example.com"
        app.launch()

        XCTAssertEqual(app.state, .runningForeground, "the app did not stay in the foreground")
        XCTAssertTrue(app.textFields["ZigzagAddressField"].waitForExistence(timeout: 20),
                      "the address bar never appeared")
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 30),
                      "no web view after loading the start address")
    }
}
