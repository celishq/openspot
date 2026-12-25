import AppKit

extension NSWorkspace {
    @MainActor
    func opens(_ url: URL) async -> Bool {
        do {
            _ = try await open(url, configuration: OpenConfiguration())
            return true
        } catch {
            return false
        }
    }
}
