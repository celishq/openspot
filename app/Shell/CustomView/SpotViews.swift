import Foundation
import OpenspotCore
import SwiftUI

@MainActor
@Observable
final class SpotViews {
    typealias Make = ([String: [String]], [String: Any], @escaping (String) -> Void) -> AnyView

    enum Phase {
        case building
        case ready(Make)
        case failed(String)
    }

    private(set) var phases: [String: Phase] = [:]
    @ObservationIgnored private var loaded: [URL: Make] = [:]
    private(set) var libraries: [String: URL] = [:]
    @ObservationIgnored private let builds: ViewBuilds
    @ObservationIgnored private var reads: [String: ViewReads] = [:]

    static var ownFile: URL?
    static let shared = SpotViews(folder: .standard())

    private static var own: [String: Make] {
        [
            AccountSheet.stepView: ShareStepLook.make,
            SharedSpot.fileView: SharedFileLook.make,
            SharedSpot.stampView: ShareStampLook.make
        ]
    }

    init(folder: SpotsFolder) {
        builds = ViewBuilds(places: [folder.url, folder.core, Self.ownFile].compactMap(\.self), trusted: [folder.core, Self.ownFile].compactMap(\.self))
        for (source, make) in Self.own { phases[source] = .ready(make) }
    }

    func phase(of source: String) -> Phase {
        phases[source] ?? .building
    }

    func isKept(_ source: String) -> Bool {
        reads[source]?.contains(.shown) == true
    }

    func readsSelection(_ source: String) -> Bool {
        reads[source]?.contains(.selection) == true
    }

    func loadViews(of parts: SheetParts) async {
        for view in parts.tree.nodes.values.compactMap(\.source) { await load(view) }
    }

    func load(_ source: String) async {
        if Self.own[source] != nil { return }
        do {
            let built = try await builds.built(of: URL(fileURLWithPath: source))
            let url = built.library
            if let make = loaded[url] {
                if libraries[source] != url { ready(source, make, from: url, reads: built.reads) }
                return
            }
            let entry = try await Task.detached { try Self.entry(of: url) }.value
            let object = Unmanaged<AnyObject>.fromOpaque(entry()).takeRetainedValue()
            guard let make = object as? Make else { throw SpotError.fault("This view has an entry that Openspot cannot read. Build it again.") }
            loaded[url] = make
            ready(source, make, from: url, reads: built.reads)
        } catch {
            libraries[source] = nil
            let reason = (error as? SpotError)?.reason ?? error.localizedDescription
            if case .failed(let kept)? = phases[source], kept == reason { return }
            phases[source] = .failed(reason)
        }
    }

    private func ready(_ source: String, _ make: @escaping Make, from url: URL, reads: ViewReads) {
        libraries[source] = url
        self.reads[source] = reads
        phases[source] = .ready(make)
    }

    private nonisolated static func entry(of url: URL) throws -> @convention(c) () -> UnsafeMutableRawPointer {
        guard let handle = dlopen(url.path, RTLD_NOW | RTLD_LOCAL) else {
            throw SpotError.fault("Openspot cannot load this view. \(String(cString: dlerror()))")
        }
        guard let symbol = dlsym(handle, ViewLibrary.entry) else {
            throw SpotError.fault("This view has no entry. Build it again.")
        }
        return unsafeBitCast(symbol, to: (@convention(c) () -> UnsafeMutableRawPointer).self)
    }
}
