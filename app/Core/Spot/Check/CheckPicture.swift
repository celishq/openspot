import Foundation

struct CheckPicture: Equatable, Sendable {
    let name: String
    let arguments: [String]

    static func all(of spots: [Spot]) -> [CheckPicture] {
        spots.flatMap { spot in
            let id = SpotID(spot.id)
            let card = CheckPicture(name: "\(id.script)-card.png", arguments: [spot.id, "--card", "wide"])
            let sheet = spot.hasSheet ? [CheckPicture(name: "\(id.script)-sheet.png", arguments: [spot.id])] : []
            let samples = id.name == id.script ? SpotSample.read(in: spot.folder, kinds: spot.kinds) : []
            return [card] + sheet + samples.flatMap { sample in sample.sizes.map { CheckPicture(of: sample, at: $0, in: spot) } }
        }
    }
}

private extension CheckPicture {
    init(of sample: SpotSample, at size: SampleSize, in spot: Spot) {
        let sampleName = (sample.id as NSString).deletingPathExtension
        switch size {
        case .card(let card): self.init(name: "sample-\(sampleName)-\(card.name).png", arguments: [spot.id, "--sample", sampleName, "--card", card.name])
        case .sheet: self.init(name: "sample-\(sampleName)-sheet.png", arguments: [spot.id, "--sample", sampleName])
        }
    }
}
