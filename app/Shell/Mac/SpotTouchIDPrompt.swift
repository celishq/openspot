import AppKit

enum SpotTouchIDPrompt {
    private static let agent = "com.apple.LocalAuthentication.UIAgent"
    private static let limit = Duration.seconds(2)
    private static let pause = Duration.milliseconds(30)

    static func waitUntilGone() async {
        let end = ContinuousClock.now + limit
        while ContinuousClock.now < end, showsOrLeads() {
            try? await Task.sleep(for: pause)
        }
    }

    private static func showsOrLeads() -> Bool {
        let owners = Set(NSRunningApplication.runningApplications(withBundleIdentifier: agent).map(\.processIdentifier))
        guard !owners.isEmpty else { return false }
        if let front = NSWorkspace.shared.frontmostApplication?.processIdentifier, owners.contains(front) { return true }
        return SpotSystemWindow.readOnScreen().contains { owners.contains($0.pid) }
    }
}
