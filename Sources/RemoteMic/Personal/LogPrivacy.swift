import Foundation

/// Shared diagnostics predate the personal app. Keep only known events and numeric/boolean
/// observations; device names, identities, application paths and free text never pass through.
enum PersonalLogPrivacy {
    private static let events = [
        "APP START", "APP STOP", "HID PERMISSIONS", "HID ACTION", "HID OPEN", "HID CLOSE",
        "VOICE FN MAPPING", "BLE CENTRAL", "BLE READY", "BLE CONNECT", "BLE DISCONNECT",
        "BLE RECONNECT", "BLE WAKE", "ATVV MIC_OPEN", "ATVV MIC_CLOSE", "ATVV STREAM",
        "ATVV AUDIO", "ATVV FRAME", "ATVV CAPS", "ATVV CAPABILITIES", "AUDIO STARTUP",
        "AUDIO DEVICES", "AUDIO REBIND", "AUDIO CONFIGURE", "AUDIO RECOVERY",
        "AUDIO ROUTE_MONITOR", "AUDIO DEFAULT_INPUT", "AUDIO OUTPUT", "LOGIN ITEM",
    ]
    private static let fields = try! NSRegularExpression(pattern:
        #"(?:^|\s)(generation|session|state|central_state|success|applied|neutralized|power_suppressed|matched|input|accessibility|bytes|partial_frame_bytes|pending_samples|samples|error_code)=(-?[0-9]+|true|false)(?=\s|$)"#)

    static func redact(_ message: String) -> String {
        // PERSONAL events are authored here with controlled, content-free fields.
        if message.hasPrefix("PERSONAL ") { return message }
        let event = events.first { message == $0 || message.hasPrefix($0 + " ") } ?? "SHARED EVENT"
        let range = NSRange(message.startIndex..., in: message)
        let safeFields = fields.matches(in: message, range: range).compactMap { match -> String? in
            guard let key = Range(match.range(at: 1), in: message),
                  let value = Range(match.range(at: 2), in: message) else { return nil }
            return "\(message[key])=\(message[value])"
        }
        return ([event, "details=redacted"] + safeFields).joined(separator: " ")
    }
}
