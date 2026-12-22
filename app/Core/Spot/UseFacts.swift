import Foundation

struct UseFacts: Sendable {
    let title: String
    let purpose: String
    let deed: String
    let symbol: String
    let owner: UseOwner?
    let object: String?
    let row: SpotCanDo.Row
}
