import SwiftUI

/// The last screen of the game. It fills an area that is about square or wider, such as a card, and cuts the edges; in a
/// taller area, such as a sheet, it shows the whole screen. The picture comes as base64 and decodes off `body`, once per
/// screen.
struct SpotView: View {
    let spot: SpotInput
    @State private var picture: NSImage?

    private var fills: Bool {
        spot.size.width >= spot.size.height * 0.9
    }

    var body: some View {
        ZStack {
            Color.clear
            if let picture {
                Image(nsImage: picture)
                    .resizable()
                    .aspectRatio(contentMode: fills ? .fill : .fit)
                    .frame(width: spot.size.width, height: spot.size.height)
                    .clipped()
            }
        }
        .task(id: spot["picture"]) {
            let text = spot["picture"]
            picture = await Task.detached { text.flatMap { Data(base64Encoded: $0) }.flatMap(NSImage.init(data:)) }.value
        }
    }
}
