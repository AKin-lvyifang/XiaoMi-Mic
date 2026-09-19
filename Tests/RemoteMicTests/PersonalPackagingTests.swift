import Foundation
import Testing

@Suite("Personal app packaging")
struct PersonalPackagingTests {
    @Test func manifestSelectsThePersonalEntrypointAndItsOwnIcon() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let url = root.appendingPathComponent("Resources/Personal/Info.plist")
        let data = try Data(contentsOf: url)
        let manifest = try #require(
            PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        )
        // Missing this Boolean launches the shared upstream entrypoint instead.
        #expect(manifest["PersonalRemote"] as? Bool == true)
        #expect(manifest["CFBundleExecutable"] as? String == "PersonalRemote")
        #expect(manifest["CFBundleIdentifier"] as? String == "com.akin.PersonalRemote")
        #expect(manifest["LSMinimumSystemVersion"] as? String == "14.0")
        #expect(manifest["LSUIElement"] as? Bool == true)
        #expect(manifest["SUFeedURL"] == nil)
        let icon = try #require(manifest["CFBundleIconFile"] as? String)
        #expect(icon == "personal-remote")
        let iconData = try Data(contentsOf: root.appendingPathComponent("Resources/Personal/\(icon).icns"))
        #expect(iconData.starts(with: Data("icns".utf8)))
    }
}
