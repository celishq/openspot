import Foundation

public actor ViewBuilds {
    static let faultLimit = 32

    static let placeFault = "Openspot draws this view once you install its spot."

    private let library: ViewLibrary
    private let places: [String]
    private let trusted: [String]
    private var building: [String: Task<URL, Error>] = [:]
    private var faults: [String: SpotError] = [:]
    private var faultOrder: [String] = []
    private var toolsFault: SpotError?

    public init(library: ViewLibrary = .standard(), places: [URL], trusted: [URL] = []) {
        self.library = library
        self.places = places.map(\.standardizedFileURL.path)
        self.trusted = trusted.map(\.standardizedFileURL.path)
    }

    var faultCount: Int {
        faults.count
    }

    public func library(of source: URL) async throws -> URL {
        try await built(of: source).library
    }

    public func built(of source: URL) async throws -> (library: URL, reads: ViewReads) {
        let path = source.standardizedFileURL.path
        guard places.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) else { throw SpotError.fault(Self.placeFault) }
        guard let text = try? Data(contentsOf: source) else {
            throw SpotError.fault("Openspot cannot find the view \(source.lastPathComponent).")
        }
        return (try await library(of: source, text: text), ViewReads(source: text))
    }

    private func library(of source: URL, text: Data) async throws -> URL {
        let macOS = ViewLibrary.neededMacOS(of: source)
        let name = ViewLibrary.keptName(of: text, macOS: macOS)
        if let fault = faults[name] { throw fault }
        if let build = building[name] { return try await build.value }
        if let kept = library.kept(text: text, macOS: macOS) { return kept }
        let carried = library.carried(of: source, text: text)
        if let carried, trusted.contains(where: { source.path == $0 || source.path.hasPrefix($0 + "/") }) { return carried }
        if let toolsFault { if let carried { return carried } else { throw toolsFault } }
        let build = Task { [library] in try await library.library(of: source, text: text, macOS: macOS) }
        building[name] = build
        defer { building[name] = nil }
        do {
            return try await build.value
        } catch let fault as SpotError {
            if fault.reason == ViewLibrary.toolsFault {
                toolsFault = fault
                if let carried { return carried }
            }
            if fault.reason.hasPrefix("\(ViewLibrary.sourceFault) \(source.lastPathComponent):"), fault.reason.contains("error:") { keep(fault, of: name) }
            throw fault
        }
    }

    private func keep(_ fault: SpotError, of name: String) {
        faults[name] = fault
        faultOrder.append(name)
        while faultOrder.count > Self.faultLimit { faults[faultOrder.removeFirst()] = nil }
    }
}
