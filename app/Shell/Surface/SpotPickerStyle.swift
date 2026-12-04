import SwiftUI

struct SpotPickerStyle: ViewModifier {
    let isSegmented: Bool

    func body(content: Content) -> some View {
        if isSegmented {
            content
                .pickerStyle(.segmented)
                .controlSize(.large)
        } else {
            content
                .pickerStyle(.menu)
        }
    }
}

extension View {
    func spotPickerStyle(segmented: Bool) -> some View {
        modifier(SpotPickerStyle(isSegmented: segmented))
    }
}
