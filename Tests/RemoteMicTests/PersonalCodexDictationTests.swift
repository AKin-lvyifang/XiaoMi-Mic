import Darwin
import XCTest
@testable import RemoteMic

final class PersonalCodexDictationTests: XCTestCase {
    func testShortPressCancelsPreparationWithoutLateKeyDown() {
        let probe = DictationProbe()
        let controller = probe.makeController()
        controller.begin()
        XCTAssertTrue(probe.requests[0].isCurrent())
        controller.end()
        XCTAssertFalse(probe.requests[0].isCurrent())
        probe.requests[0].complete(.success(42))
        XCTAssertTrue(probe.events.isEmpty)
    }

    func testHoldSendsOneDownAndMatchingUpToThePreparedProcess() {
        let probe = DictationProbe()
        let controller = probe.makeController()
        controller.begin()
        controller.begin()
        XCTAssertEqual(probe.requests.count, 1)
        probe.requests[0].complete(.success(42))
        controller.begin()
        probe.requests[0].complete(.success(99))
        XCTAssertEqual(probe.events, [.init(process: 42, isDown: true)])
        controller.end()
        controller.end()
        XCTAssertEqual(probe.events, [.init(process: 42, isDown: true), .init(process: 42, isDown: false)])
    }

    func testOldCallbackCannotStartOrEndANewHold() {
        let probe = DictationProbe()
        let controller = probe.makeController()
        controller.begin()
        controller.end()
        controller.begin()
        probe.requests[0].complete(.success(11))
        XCTAssertTrue(probe.events.isEmpty)
        probe.requests[1].complete(.success(22))
        probe.requests[0].complete(.failure(.composerFocusFailed))
        controller.end()
        XCTAssertEqual(probe.events, [.init(process: 22, isDown: true), .init(process: 22, isDown: false)])
    }

    func testTargetPreparationFailureDoesNotPostAndRetriesOnlyOnANewPress() {
        let probe = DictationProbe()
        let controller = probe.makeController()
        controller.begin()
        probe.requests[0].complete(.failure(.targetNotFrontmost))
        controller.begin()
        XCTAssertEqual(probe.requests.count, 1)
        controller.end()
        XCTAssertTrue(probe.events.isEmpty)
        XCTAssertTrue(probe.logs.contains { $0.contains("reason=target_not_frontmost") })
        controller.begin()
        XCTAssertEqual(probe.requests.count, 2)
    }

    func testPermissionDenialBeforeOrDuringPreparationNeverPosts() {
        let probe = DictationProbe()
        probe.trusted = false
        let controller = probe.makeController()
        controller.begin()
        XCTAssertTrue(probe.requests.isEmpty)
        XCTAssertTrue(probe.logs.contains { $0.contains("reason=accessibility_required") })
        controller.end()
        probe.trusted = true
        controller.begin()
        probe.trusted = false
        probe.requests[0].complete(.success(42))
        controller.end()
        XCTAssertTrue(probe.events.isEmpty)
    }

    func testFailedDownDoesNotCreateAnUnmatchedKeyUp() {
        let probe = DictationProbe()
        probe.acceptsPosts = false
        let controller = probe.makeController()
        controller.begin()
        probe.requests[0].complete(.success(42))
        controller.end()
        XCTAssertEqual(probe.events, [.init(process: 42, isDown: true)])
        XCTAssertTrue(probe.logs.contains { $0.contains("reason=key_down_not_submitted") })
    }
}

private final class DictationProbe {
    struct Event: Equatable { let process: pid_t; let isDown: Bool }
    struct Request {
        let isCurrent: () -> Bool
        let complete: (Result<pid_t, PersonalCodexDictation.PreparationFailure>) -> Void
    }
    var requests: [Request] = []
    var events: [Event] = []
    var logs: [String] = []
    var trusted = true
    var acceptsPosts = true

    func makeController() -> PersonalCodexDictation {
        PersonalCodexDictation(
            prepare: { [unowned self] current, complete in
                requests.append(.init(isCurrent: current, complete: complete))
            },
            postEvent: { [unowned self] process, isDown in
                events.append(.init(process: process, isDown: isDown))
                return acceptsPosts
            },
            accessibilityTrusted: { [unowned self] in trusted },
            log: { [unowned self] in logs.append($0) }
        )
    }
}
