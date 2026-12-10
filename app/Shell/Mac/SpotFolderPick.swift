import AppKit
import OpenspotCore
import UniformTypeIdentifiers

@MainActor
enum SpotFolderPick {
    static func pick(takesSpots: Bool = false) async -> URL? {
        let window = NSOpenPanel()
        window.canChooseFiles = takesSpots
        window.canChooseDirectories = true
        window.treatsFilePackagesAsDirectories = false
        if takesSpots { window.allowedContentTypes = [.folder, UTType(exportedAs: "dev.openspot.spot")] }
        window.allowsMultipleSelection = false
        window.canCreateDirectories = true
        window.level = .modalPanel
        let previous = NSWorkspace.shared.frontmostApplication.flatMap { $0.processIdentifier == ProcessInfo.processInfo.processIdentifier ? nil : $0 }
        NSApp.activate()
        let shown = window
        let response = await withTaskCancellationHandler {
            await withCheckedContinuation { answer in window.begin { answer.resume(returning: $0) } }
        } onCancel: {
            Task { @MainActor in shown.cancel(nil) }
        }
        if !NSApp.windows.contains(where: { $0 is SpotsPanel && $0.isVisible }) { previous?.activate() }
        return response == .OK ? window.url : nil
    }
}
