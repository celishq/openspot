import SwiftUI

struct ManageSwitch<Value: Hashable>: View {
    let title: String
    let options: [(title: String, symbol: String, value: Value)]
    let selection: Value
    let pick: (Value) -> Void

    var body: some View {
        Picker(title, selection: Binding(get: { selection }, set: { pick($0) })) {
            ForEach(options, id: \.value) { option in
                Label(option.title, systemImage: option.symbol)
                    .labelStyle(.iconOnly)
                    .help(option.title)
                    .tag(option.value)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .help(title)
    }
}
