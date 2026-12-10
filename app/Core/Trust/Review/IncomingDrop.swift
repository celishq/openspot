import Foundation
import Observation

@MainActor
@Observable
public final class IncomingDrop {
    @ObservationIgnored public internal(set) var paths: [String] = []
    @ObservationIgnored var readPaths: [String] = []
    @ObservationIgnored var read: Task<Void, Never>?
    @ObservationIgnored var watch: Task<Void, Never>?
    var spot: SpotDrop?
    var isPointerOver = false
    var isOverLibrary = false
    public internal(set) var field: SpotDrop?
    public internal(set) var showsField = false
    @ObservationIgnored public internal(set) var openedPanel = false
    @ObservationIgnored var isSettling = false

    nonisolated deinit {}
}
