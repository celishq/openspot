import Foundation

public protocol MacImages: Sendable {
    func text(in image: Data) async throws -> [String]
    func codes(in image: Data) async throws -> [ImageCode]
}
