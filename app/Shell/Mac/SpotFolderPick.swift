import AppKit
import OpenspotCore
import UniformTypeIdentifiers

@MainActor
enum SpotFolderPick {
    static func pick(takesSpots: Bool = false, files: [UTType] = [], in folder: URL? = nil) async -> URL? {
        let window = NSOpenPanel()
        window.canChooseFiles = takesSpots || !files.isEmpty
        window.canChooseDirectories = files.isEmpty
        window.treatsFilePackagesAsDirectories = false
        if takesSpots { window.allowedContentTypes = [.folder, UTType(exportedAs: "dev.openspot.spot")] }
        if !files.isEmpty { window.allowedContentTypes = files }
        window.directoryURL = folder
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
