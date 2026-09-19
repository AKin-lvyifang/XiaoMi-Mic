import AppKit
import XCTest
@testable import RemoteMic

final class PersonalInputTests: XCTestCase {
    func testPersonalDiagnosticsKeepRemoteEdgesAndOutcomeWithoutCustomPayload() {
        let name = "PersonalDiagnosticsTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = AppSettings(defaults: defaults)
        var config = PersonalConfiguration.defaults
        config.set(.init(action: .customShortcut, shortcut: .init(
            keyCode: 49, modifierFlags: .command, keyLabel: "private-shortcut-label")),
            button: .tv, trigger: .singleClick)
        config.apply(to: settings)
        var logs: [String] = []
        let monitor = HIDRemoteMonitor(settings: settings, personalMode: true,
            scheduler: PersonalTestScheduler(), runtimePermissions: { true },
            actionPerformer: { _, _, _ in true },
            diagnosticLogger: { logs.append(PersonalLogPrivacy.redact($0)) })
        monitor.connectSimulatedDevice(fingerprint: "private-device-identity", profileID: UUID())
        monitor.handleSimulatedReport(reportID: 1, data: Data([0x35, 0, 0, 0, 0, 0]))
        monitor.handleSimulatedReport(reportID: 1, data: Data([0x35, 0, 0, 0, 0, 0]))
        monitor.handleSimulatedReport(reportID: 1, data: Data([0x04, 0, 0, 0, 0, 0]))
        monitor.handleSimulatedReport(reportID: 1, data: Data(repeating: 0, count: 6))

        XCTAssertEqual(logs.filter { $0.hasPrefix("PERSONAL ") }, [
            "PERSONAL HID_EDGE button=tv edge=down",
            "PERSONAL HID_ACTION button=tv trigger=singleClick action=customShortcut success=true",
            "PERSONAL HID_EDGE button=tv edge=up",
        ])
        XCTAssertFalse(logs.contains { $0.contains("private-") })
        monitor.disconnectSimulatedDevice()
    }

    func testPersonalDiagnosticsPreserveFailedActionOutcome() {
        let name = "PersonalDiagnosticsTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = AppSettings(defaults: defaults)
        var config = PersonalConfiguration.defaults
        config.set(.init(action: .missionControl, shortcut: nil), button: .tv, trigger: .singleClick)
        config.apply(to: settings)
        var logs: [String] = []
        let monitor = HIDRemoteMonitor(settings: settings, personalMode: true,
            scheduler: PersonalTestScheduler(), runtimePermissions: { true },
            actionPerformer: { _, _, _ in false },
            diagnosticLogger: { logs.append(PersonalLogPrivacy.redact($0)) })
        monitor.connectSimulatedDevice(fingerprint: "fixture", profileID: UUID())
        monitor.handleSimulatedReport(reportID: 1, data: Data([0x35, 0, 0, 0, 0, 0]))

        XCTAssertTrue(logs.contains("PERSONAL HID_ACTION button=tv trigger=singleClick action=missionControl success=false"))
        XCTAssertFalse(logs.contains { $0.hasPrefix("PERSONAL HID_ACTION") && $0.contains("success=true") })
    }

    func testAudioAdmissionRejectsUnavailableOutputWithoutStartingStream() {
        let name = "PersonalAdmissionTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let delegate = PersonalBluetoothProbe()
        let bridge = XiaomiBluetoothBridge(settings: AppSettings(defaults: defaults), delegate: delegate)
        var audioRequests = 0
        bridge.onVoiceRequested = { audioRequests += 1; return false }
        bridge.allowVoice = { false }
        XCTAssertFalse(bridge.requestMicrophoneOpen())
        bridge.startStreaming()
        bridge.handleAudio(Data(repeating: 1, count: 134))
        XCTAssertEqual(audioRequests, 0)
        XCTAssertEqual(delegate.started, 0)
        XCTAssertEqual(delegate.decoded, 0)
        bridge.allowVoice = { true }
        bridge.startStreaming()
        XCTAssertEqual(audioRequests, 1)
        XCTAssertEqual(delegate.started, 0, "Unavailable audio output must not start a stream")
    }

    func testPersonalLogsExcludeDeviceIdentityAndPaths() {
        let text = "AUDIO DEVICES refreshed outputs={name=Private Desk id=123} path=/Users/example/a uid=secret session=3 success=false"
        XCTAssertEqual(PersonalLogPrivacy.redact(text), "AUDIO DEVICES details=redacted session=3 success=false")
        XCTAssertEqual(PersonalLogPrivacy.redact("Private\ntext /Users/example"), "SHARED EVENT details=redacted")
        XCTAssertEqual(PersonalLogPrivacy.redact("PERSONAL VOICE phase=failed reason=key_up"),
                       "PERSONAL VOICE phase=failed reason=key_up")
    }

    func testPowerMappingPreservedIncludingExternalChangeDuringRun() {
        let powerSource = RemoteVoiceFunctionMappingPolicy.suppressedRemotePowerKey.source
        let power = HIDUsageMapping(source: powerSource, destination: 1234)
        var mappings = [power]
        let mapper = RemoteVoiceFunctionMapper(serviceProvider: {
            [.init(registryID: 1, readMappings: { mappings }, setMappings: { mappings = $0; return true })]
        })
        XCTAssertTrue(mapper.apply(neutralizeVoiceKey: true, preservePowerMapping: true))
        XCTAssertTrue(mapper.isVoiceKeyNeutralized)
        XCTAssertFalse(mapper.isPowerKeySuppressed)
        XCTAssertEqual(mappings.first { $0.source == powerSource }, power)
        let changed = HIDUsageMapping(source: powerSource, destination: 5678)
        mappings.removeAll { $0.source == powerSource }; mappings.append(changed)
        mapper.restore()
        XCTAssertEqual(mappings, [changed])
        XCTAssertTrue(HIDPermissionGate.canMonitor(mappingEnabled: true, inputMonitoringGranted: true,
            accessibilityGranted: true, powerKeySuppressed: false, preservesNativePower: true))
        XCTAssertFalse(HIDPermissionGate.canMonitor(mappingEnabled: true, inputMonitoringGranted: true,
            accessibilityGranted: true, powerKeySuppressed: false))
    }

    func testPersonalRawPowerPassesAndVoiceEdgesAreImmediateWithoutGestures() {
        let name = "PersonalInputTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = AppSettings(defaults: defaults)
        PersonalConfiguration.defaults.apply(to: settings)
        let scheduler = PersonalTestScheduler()
        var actions: [RemoteButton] = []
        var voiceEdges: [Bool] = []
        let monitor = HIDRemoteMonitor(settings: settings, personalMode: true,
            scheduler: scheduler, runtimePermissions: { true },
            actionPerformer: { button, _, _ in actions.append(button); return true })
        monitor.onPersonalVoiceKey = { voiceEdges.append($0) }
        monitor.connectSimulatedDevice(fingerprint: "personal-fixture", profileID: UUID(), isSeized: false)
        monitor.handleSimulatedReport(reportID: 1, data: Data([0x66, 0, 0x3e, 0, 0, 0]))
        monitor.handleSimulatedReport(reportID: 1, data: Data([0x66, 0, 0x3e, 0, 0, 0]))
        XCTAssertEqual(voiceEdges, [true])
        XCTAssertTrue(actions.isEmpty)
        XCTAssertTrue(scheduler.tasks.isEmpty)
        monitor.handleSimulatedReport(reportID: 1, data: Data(repeating: 0, count: 6))
        XCTAssertEqual(voiceEdges, [true, false])
        monitor.handleSimulatedReport(reportID: 1, data: Data([0x52, 0, 0, 0, 0, 0]))
        XCTAssertEqual(actions, [.up])
        monitor.disconnectSimulatedDevice()
    }

    func testPagePresetRepeatsButArbitraryShortcutDoesNot() {
        let name = "PersonalInputTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = AppSettings(defaults: defaults)
        var config = PersonalConfiguration.defaults
        config.apply(.pages); config.apply(to: settings)
        let scheduler = PersonalTestScheduler()
        var actions = 0
        let monitor = HIDRemoteMonitor(settings: settings, personalMode: true, scheduler: scheduler,
            runtimePermissions: { true }, actionPerformer: { _, _, _ in actions += 1; return true })
        monitor.connectSimulatedDevice(fingerprint: "pages", profileID: settings.selectedRemoteProfileID ?? UUID())
        monitor.handleSimulatedReport(reportID: 1, data: Data([0x52, 0, 0, 0, 0, 0]))
        XCTAssertEqual(actions, 1)
        XCTAssertEqual(scheduler.tasks.count, 1)
        scheduler.tasks[0].body()
        XCTAssertEqual(actions, 2)
        monitor.handleSimulatedReport(reportID: 1, data: Data(repeating: 0, count: 6))
        XCTAssertTrue(scheduler.tasks[0].cancelled)
        monitor.disconnectSimulatedDevice()
    }
}

private final class PersonalBluetoothProbe: XiaomiBluetoothBridgeDelegate {
    var started = 0
    var decoded = 0
    func bluetoothBridge(_ bridge: XiaomiBluetoothBridge, didChange state: BluetoothBridgeState) {}
    func bluetoothBridgeDidStartVoice(_ bridge: XiaomiBluetoothBridge) { started += 1 }
    func bluetoothBridgeDidStopVoice(_ bridge: XiaomiBluetoothBridge) {}
    func bluetoothBridge(_ bridge: XiaomiBluetoothBridge, didDecode samples: [Int16]) { decoded += samples.count }
    func bluetoothBridge(_ bridge: XiaomiBluetoothBridge, didUpdateBatteryLevel level: Int?) {}
    func bluetoothBridge(_ bridge: XiaomiBluetoothBridge, didIdentifyRemoteModel model: XiaomiRemoteModel) {}
    func bluetoothBridge(_ bridge: XiaomiBluetoothBridge, didUpdatePowerState state: RemotePowerState?) {}
}

private final class PersonalTestTask: HIDRemoteScheduledTask {
    let body: () -> Void
    var cancelled = false
    init(_ body: @escaping () -> Void) { self.body = body }
    func cancel() { cancelled = true }
}
private final class PersonalTestScheduler: HIDRemoteScheduling {
    var tasks: [PersonalTestTask] = []
    func schedule(afterMilliseconds: UInt64, repeatingEveryMilliseconds: UInt64?, _ action: @escaping () -> Void) -> HIDRemoteScheduledTask {
        let task = PersonalTestTask(action); tasks.append(task); return task
    }
}
