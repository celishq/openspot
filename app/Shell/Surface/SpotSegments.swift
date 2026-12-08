import AppKit
import SwiftUI

struct SpotSegments<Value: Hashable>: NSViewRepresentable {
    let label: String
    let titles: [String]
    let values: [Value]
    let symbols: [String]
    let isTabs: Bool
    @Binding var selection: Value

    init(_ label: String, selection: Binding<Value>, options: [(title: String, value: Value)], symbols: [String] = [], isTabs: Bool = true) {
        self.label = label
        titles = options.map(\.title)
        values = options.map(\.value)
        self.symbols = symbols
        self.isTabs = isTabs
        _selection = selection
    }

    init(_ label: String, selection: Binding<Value>, choices: [Value]) where Value == String {
        self.init(label, selection: selection, options: choices.map { ($0, $0) })
    }

    func makeNSView(context: Context) -> NSSegmentedControl {
        let control = SpotSegmentedControl(labels: titles, trackingMode: .selectOne, target: context.coordinator, action: #selector(Pick.pick(_:)))
        control.borderShape = .capsule
        if #available(macOS 27.0, *), isTabs {
            control.role = .tabs
        }
        for axis in [NSLayoutConstraint.Orientation.horizontal, .vertical] {
            control.setContentHuggingPriority(.required, for: axis)
            control.setContentCompressionResistancePriority(.required, for: axis)
        }
        return control
    }

    func updateNSView(_ control: NSSegmentedControl, context: Context) {
        context.coordinator.segments = self
        if control.segmentCount != titles.count {
            control.segmentCount = titles.count
        }
        for (index, title) in titles.enumerated() {
            if symbols.indices.contains(index) {
                guard control.toolTip(forSegment: index) != title else { continue }
                control.setLabel("", forSegment: index)
                control.setImage(NSImage(systemSymbolName: symbols[index], accessibilityDescription: title), forSegment: index)
                control.setToolTip(title, forSegment: index)
            } else if control.label(forSegment: index) != title {
                control.setLabel(title, forSegment: index)
            }
        }
        let index = values.firstIndex(of: selection) ?? -1
        if control.selectedSegment != index {
            control.selectedSegment = index
        }
        control.setAccessibilityLabel(label)
    }

    func makeCoordinator() -> Pick {
        Pick(segments: self)
    }

    @MainActor
    final class Pick: NSObject {
        var segments: SpotSegments

        init(segments: SpotSegments) {
            self.segments = segments
        }

        @objc func pick(_ control: NSSegmentedControl) {
            guard segments.values.indices.contains(control.selectedSegment) else { return }
            segments.selection = segments.values[control.selectedSegment]
        }
    }
}
