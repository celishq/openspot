import AppKit
import OpenspotCore
import UniformTypeIdentifiers

@MainActor
final class FileDialog: NSObject, NSOpenSavePanelDelegate {
    private let window = NSOpenPanel()
    private let spot: Spot?

    private init(files: Bool, folders: Bool, types: [UTType] = [], of spot: Spot? = nil) {
        self.spot = spot
        super.init()
        window.canChooseFiles = files
        window.canChooseDirectories = folders
        window.canCreateDirectories = spot == nil
        window.allowsMultipleSelection = spot != nil
        window.treatsFilePackagesAsDirectories = false
        window.level = .modalPanel
        if !types.isEmpty { window.allowedContentTypes = types }
        if spot != nil { window.delegate = self }
    }

    private convenience init(_ pick: FilePick, at path: String? = nil) {
        let types = pick.types.compactMap { UTType($0) } + pick.endings.compactMap { UTType(filenameExtension: $0) }
        self.init(files: pick.takesFiles, folders: pick.takesFolders, types: types)
        window.allowsMultipleSelection = pick.isMany
        window.directoryURL = (path ?? pick.start).map { URL(fileURLWithPath: $0) }
    }

    static func folder() async -> URL? {
        await FileDialog(files: false, folders: true).pick()
    }

    static func spots() async -> URL? {
        await FileDialog(files: true, folders: true, types: [.folder, UTType(exportedAs: "dev.openspot.spot")]).pick()
    }

    static func file(of types: [UTType]) async -> URL? {
        await FileDialog(files: true, folders: false, types: types).pick()
    }

    static func pick(_ pick: FilePick, at path: String? = nil) async -> URL? {
        await FileDialog(pick, at: path).pick()
    }

    static func files(of pick: FilePick) async -> [URL] {
        await FileDialog(pick).answer()
    }

    static func files(for spot: Spot) async -> [URL] {
        await FileDialog(files: spot.takesFiles, folders: spot.takesFolders, of: spot).answer()
    }

    private func pick() async -> URL? {
        let previous = NSWorkspace.shared.frontmostApplication.flatMap { $0.processIdentifier == ProcessInfo.processInfo.processIdentifier ? nil : $0 }
        NSApp.activate()
        let picked = await answer().first
        if !NSApp.windows.contains(where: { $0 is SpotsPanel && $0.isVisible }) { previous?.activate() }
        return picked
    }

    private func answer() async -> [URL] {
        let shown = window
        let response = await withTaskCancellationHandler {
            await withCheckedContinuation { answer in window.begin { answer.resume(returning: $0) } }
        } onCancel: {
            Task { @MainActor in shown.cancel(nil) }
        }
        return response == .OK ? window.urls : []
    }

    func panel(_ sender: Any, shouldEnable url: URL) -> Bool {
        guard let spot else { return true }
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        return (values?.isDirectory == true && values?.isPackage != true) || spot.takes(Thing(files: FileKinds.Disk().read([url.path])))
    }
}
