import OpenspotCore
import SwiftUI

struct SignedReleaseList: View {
    let releases: [SignedRelease]
    let showsKey: Bool
    let flip: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(releases.indices, id: \.self) { index in
                SignedReleaseRow(
                    release: releases[index],
                    above: index == 0 ? .none : releases[index - 1].isFork ? .broken : .solid,
                    below: index == releases.count - 1 ? .none : releases[index].isFork ? .broken : .solid,
                    showsKey: showsKey, flip: flip
                )
            }
        }
    }
}
