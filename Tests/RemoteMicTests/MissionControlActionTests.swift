import AppKit
import XCTest
@testable import RemoteMic

final class MissionControlActionTests: XCTestCase {
    func testMissionControlOpensTheSystemAppWithoutInjectingAConfigurableShortcut() {
        var opened: [URL] = []
        let submitted = KeyboardInjector.send(
            .missionControl,
            missionControlOpener: { opened.append($0); return true },
            accessibilityTrusted: { false },
            keyPoster: { _, _ in XCTFail("Mission Control must not depend on a keyboard shortcut") },
            keyStatePoster: { _, _, _ in XCTFail("Mission Control must not inject key events"); return false }
        )

        XCTAssertTrue(submitted)
        XCTAssertEqual(opened.map(\.path), ["/System/Applications/Mission Control.app"])
    }

    func testFailedSystemAppOpenIsReportedAndDoesNotFallbackToKeys() {
        var attempts = 0
        let submitted = KeyboardInjector.send(
            .missionControl,
            missionControlOpener: { _ in attempts += 1; return false },
            accessibilityTrusted: { true },
            keyPoster: { _, _ in XCTFail("An open failure must not trigger an assumed shortcut") }
        )

        XCTAssertFalse(submitted)
        XCTAssertEqual(attempts, 1)
    }

    func testMissionControlPersistsAsASystemActionWithoutHoldRepeat() throws {
        var configuration = PersonalConfiguration.defaults
        configuration.set(.init(action: .missionControl, shortcut: nil), button: .tv, trigger: .singleClick)
        let restored = try JSONDecoder().decode(PersonalConfiguration.self, from: JSONEncoder().encode(configuration))
        let action = restored.binding(.tv, .singleClick).action

        XCTAssertEqual(action, .missionControl)
        XCTAssertEqual(action.category, .systemAndMedia)
        XCTAssertFalse(action.allowsRepeat)
        XCTAssertNil(action.presetApplication)
    }
}
