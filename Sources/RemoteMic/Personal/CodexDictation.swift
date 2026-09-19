import AppKit
import CoreGraphics

/// Main-thread controller for Codex's Ctrl-Shift-D press-and-hold shortcut.
final class PersonalCodexDictation {
    enum PreparationFailure: String, Error {
        case accessibilityRequired = "accessibility_required"
        case applicationUnavailable = "application_unavailable"
        case activationFailed = "activation_failed"
        case targetNotFrontmost = "target_not_frontmost"
        case composerFocusFailed = "composer_focus_failed"
    }

    /// Implementations deliver completion on the main thread and honor cancellation before side effects.
    typealias Preparation = (@escaping () -> Bool, @escaping (Result<pid_t, PreparationFailure>) -> Void) -> Void
    typealias EventPoster = (pid_t, Bool) -> Bool

    private static let bundleIdentifier = "com.openai.codex"
    private let prepare: Preparation
    private let postEvent: EventPoster
    private let accessibilityTrusted: () -> Bool
    private let log: (String) -> Void
    private var generation: UInt64 = 0
    private var isPressed = false
    private var isPreparing = false
    private var heldProcess: pid_t?

    init(
        prepare: @escaping Preparation = PersonalCodexDictation.prepareCodex,
        postEvent: @escaping EventPoster = PersonalCodexDictation.postToCodex,
        accessibilityTrusted: @escaping () -> Bool = { KeyboardInjector.isAccessibilityTrusted },
        log: @escaping (String) -> Void = AppLogger.shared.write
    ) {
        self.prepare = prepare
        self.postEvent = postEvent
        self.accessibilityTrusted = accessibilityTrusted
        self.log = log
    }

    func begin() {
        guard !isPressed else { return }
        isPressed = true
        generation &+= 1
        let request = generation
        guard accessibilityTrusted() else {
            log("PERSONAL CODEX_DICTATION phase=failed reason=accessibility_required")
            return
        }
        isPreparing = true
        prepare({ [weak self] in
            self?.isPressed == true && self?.generation == request
        }, { [weak self] result in
            guard let self, self.isPressed, self.generation == request, self.isPreparing else { return }
            self.isPreparing = false
            guard self.accessibilityTrusted() else {
                self.log("PERSONAL CODEX_DICTATION phase=failed reason=accessibility_required")
                return
            }
            switch result {
            case let .failure(reason):
                self.log("PERSONAL CODEX_DICTATION phase=failed reason=\(reason.rawValue)")
            case let .success(process):
                guard self.postEvent(process, true) else {
                    self.log("PERSONAL CODEX_DICTATION phase=failed reason=key_down_not_submitted")
                    return
                }
                self.heldProcess = process
                self.log("PERSONAL CODEX_DICTATION phase=started key=down target_response=unknown")
            }
        })
    }

    func end() {
        guard isPressed || heldProcess != nil else { return }
        isPressed = false
        isPreparing = false
        generation &+= 1
        guard let process = heldProcess else { return }
        heldProcess = nil
        let submitted = postEvent(process, false)
        log("PERSONAL CODEX_DICTATION phase=ended key=up submitted=\(submitted) target_response=unknown")
    }

    private static func prepareCodex(
        isCurrent: @escaping () -> Bool,
        completion: @escaping (Result<pid_t, PreparationFailure>) -> Void
    ) {
        guard isCurrent() else { return }
        guard KeyboardInjector.isAccessibilityTrusted else {
            completion(.failure(.accessibilityRequired))
            return
        }
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier)
            .filter { !$0.isTerminated }
        let frontmost = NSWorkspace.shared.frontmostApplication
        if let application = running.first(where: { $0.processIdentifier == frontmost?.processIdentifier }) ?? running.first {
            _ = application.activate(options: [.activateIgnoringOtherApps])
            awaitFrontmost(application, isCurrent: isCurrent, completion: completion, attempt: 0)
            return
        }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else {
            completion(.failure(.applicationUnavailable))
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        configuration.createsNewApplicationInstance = false
        NSWorkspace.shared.openApplication(at: url, configuration: configuration) { application, error in
            DispatchQueue.main.async {
                guard isCurrent() else { return }
                guard error == nil, let application, application.bundleIdentifier == bundleIdentifier else {
                    completion(.failure(.activationFailed))
                    return
                }
                awaitFrontmost(application, isCurrent: isCurrent, completion: completion, attempt: 0)
            }
        }
    }

    private static func awaitFrontmost(
        _ application: NSRunningApplication,
        isCurrent: @escaping () -> Bool,
        completion: @escaping (Result<pid_t, PreparationFailure>) -> Void,
        attempt: Int
    ) {
        guard isCurrent() else { return }
        guard !application.isTerminated, application.bundleIdentifier == bundleIdentifier else {
            completion(.failure(.activationFailed))
            return
        }
        guard KeyboardInjector.isAccessibilityTrusted else {
            completion(.failure(.accessibilityRequired))
            return
        }
        let process = application.processIdentifier
        if isFrontmostCodex(process) {
            let accepted = KeyboardInjector.focusFrontmostComposer { focused in
                guard isCurrent() else { return }
                guard focused else { completion(.failure(.composerFocusFailed)); return }
                guard isFrontmostCodex(process) else { completion(.failure(.targetNotFrontmost)); return }
                completion(.success(process))
            }
            if !accepted { completion(.failure(.composerFocusFailed)) }
        } else if attempt < 20 {
            // Delay only schedules the next observation; elapsed time never counts as activation success.
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(75)) {
                awaitFrontmost(application, isCurrent: isCurrent, completion: completion, attempt: attempt + 1)
            }
        } else {
            completion(.failure(.targetNotFrontmost))
        }
    }

    private static func isFrontmostCodex(_ process: pid_t) -> Bool {
        guard let application = NSWorkspace.shared.frontmostApplication else { return false }
        return application.processIdentifier == process && application.bundleIdentifier == bundleIdentifier
    }

    private static func postToCodex(_ process: pid_t, isDown: Bool) -> Bool {
        guard let application = NSRunningApplication(processIdentifier: process),
              !application.isTerminated, application.bundleIdentifier == bundleIdentifier,
              !isDown || (isFrontmostCodex(process) && KeyboardInjector.isAccessibilityTrusted),
              let source = CGEventSource(stateID: .privateState),
              let event = CGEvent(keyboardEventSource: source, virtualKey: 2, keyDown: isDown)
        else { return false }
        event.flags = [.maskControl, .maskShift]
        event.setIntegerValueField(.keyboardEventAutorepeat, value: 0)
        event.setIntegerValueField(.eventSourceUserData, value: KeyboardInjector.syntheticEventMarker)
        event.postToPid(process)
        return true
    }
}
