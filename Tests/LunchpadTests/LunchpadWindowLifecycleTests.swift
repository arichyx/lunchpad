import AppKit
import XCTest
@testable import Lunchpad

@MainActor
final class LunchpadWindowLifecycleTests: XCTestCase {
    private var window: LunchpadWindow?

    override func tearDown() async throws {
        if let window {
            window.close()
            try await Task.sleep(for: .milliseconds(300))
            window.orderOut(nil)
        }
        window = nil
        try await super.tearDown()
    }

    private func pump(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    func testPresentingDuringTheCloseFadeKeepsTheLauncherOnScreen() throws {
        let screen = try XCTUnwrap(NSScreen.main, "Needs a display")
        let defaults = try XCTUnwrap(
            UserDefaults(suiteName: "LunchpadWindowLifecycleTests.\(UUID().uuidString)")
        )
        let window = LunchpadWindow(
            items: [],
            localizer: AppLocalizer(language: .english),
            rootPageStore: RootPageStore(defaults: defaults)
        )
        self.window = window

        window.show(on: screen)
        pump(0.05)
        XCTAssertTrue(window.isPresented)

        window.close()
        XCTAssertTrue(window.isVisible)
        XCTAssertFalse(window.isPresented, "A fading launcher counts as hidden for activation")

        window.show(on: screen)
        pump(0.6)

        XCTAssertTrue(window.isVisible, "The interrupted close must not hide the new presentation")
        XCTAssertTrue(window.isPresented)
    }
}
