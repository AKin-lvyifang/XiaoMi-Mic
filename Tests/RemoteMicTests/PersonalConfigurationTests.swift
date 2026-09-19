import XCTest
@testable import RemoteMic

final class PersonalConfigurationTests: XCTestCase {
    @MainActor func testSystemActionCanBeChangedSavedAndReopenedWithoutStaleConfirmation() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = PersonalConfigurationStore(url: root.appendingPathComponent("settings.json"))
        let session = PersonalSettingsSession(configuration: .defaults, persist: store.save, apply: { _, _ in })
        session.draft.set(.init(action: .showDesktop, shortcut: nil), button: .tv, trigger: .singleClick)
        XCTAssertTrue(session.isDirty)
        XCTAssertTrue(session.save(startIfStopped: false))
        XCTAssertFalse(session.message.isEmpty)
        session.draft.set(.init(action: .missionControl, shortcut: nil), button: .tv, trigger: .singleClick)
        XCTAssertTrue(session.isDirty)
        XCTAssertEqual(session.message, "")
        XCTAssertTrue(session.save(startIfStopped: false))
        XCTAssertFalse(session.isDirty)
        let reopened = try store.load()
        XCTAssertEqual(reopened.binding(.tv, .singleClick).action, .missionControl)
        XCTAssertEqual(reopened.voiceMode, .function)
        XCTAssertEqual(reopened.voiceUse, .speech)
    }

    func testLegacyMicrophoneUseLoadsAsKeyMappingAndCodexRoundTrips() throws {
        let decoder = JSONDecoder()
        XCTAssertEqual(try decoder.decode(PersonalVoiceUse.self, from: Data("\"shortcut\"".utf8)), .speech)
        XCTAssertEqual(try decoder.decode(PersonalVoiceUse.self, from: Data("\"speech\"".utf8)), .speech)
        var config = PersonalConfiguration.defaults
        config.voiceUse = .codex
        XCTAssertEqual(try decoder.decode(PersonalConfiguration.self, from: JSONEncoder().encode(config)), config)
    }

    func testVerticalPresetOnlyReplacesUpDownAndClearsSecondaryGestures() throws {
        var config = PersonalConfiguration.defaults
        config.set(.init(action: .showDesktop, shortcut: nil), button: .up, trigger: .doubleClick)
        let other = config.bindings[.menu]
        config.apply(.pages)
        XCTAssertEqual(config.binding(.up, .singleClick).shortcut?.keyCode, 116)
        XCTAssertEqual(config.binding(.down, .singleClick).shortcut?.keyCode, 121)
        XCTAssertEqual(config.binding(.up, .doubleClick), .disabled)
        XCTAssertEqual(config.bindings[.menu], other)
        try config.validate()
    }

    @MainActor func testDraftDiscardFailedSaveAndPausedClose() {
        var writes: [PersonalConfiguration] = []
        var starts: [Bool] = []
        let session = PersonalSettingsSession(configuration: .defaults,
            persist: { writes.append($0) }, apply: { _, start in starts.append(start) })
        session.draft.launchAtLogin = true
        XCTAssertTrue(writes.isEmpty)
        session.discard()
        XCTAssertFalse(session.isDirty)
        session.draft.voiceUse = .codex
        XCTAssertTrue(session.save(startIfStopped: false))
        XCTAssertEqual(starts, [false])
        XCTAssertEqual(writes.count, 1)
        let failing = PersonalSettingsSession(configuration: .defaults,
            persist: { _ in throw CocoaError(.fileWriteNoPermission) }, apply: { _, _ in XCTFail("Must not apply") })
        failing.draft.launchAtLogin = true
        XCTAssertFalse(failing.save(startIfStopped: true))
        XCTAssertTrue(failing.isDirty)
        XCTAssertEqual(failing.saved, .defaults)
    }

    func testAtomicStoreRoundTripAndPowerCannotBeConfigured() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = PersonalConfigurationStore(url: root.appendingPathComponent("settings.json"))
        var config = PersonalConfiguration.defaults
        config.apply(.scroll)
        config.set(.init(action: .showDesktop, shortcut: nil), button: .power, trigger: .singleClick)
        XCTAssertNil(config.bindings[.power])
        try store.save(config)
        XCTAssertEqual(try store.load(), config)
    }
}
