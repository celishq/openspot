import Foundation

@MainActor
final class HubMeter {
    @TaskLocal nonisolated static var meter: HubMeter?

    var pageLoads = 0
    var queryFolds = 0
    var listBuilds = 0
    var rowBuilds = 0
    var shelves = 0
}
