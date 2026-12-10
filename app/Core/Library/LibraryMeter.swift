import Foundation

@MainActor
final class LibraryMeter {
    @TaskLocal nonisolated static var meter: LibraryMeter?

    var pageLoads = 0
    var queryFolds = 0
    var listBuilds = 0
    var rowBuilds = 0
    var shelves = 0
}
