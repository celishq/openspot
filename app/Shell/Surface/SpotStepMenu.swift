import AppKit
import SwiftUI

struct SpotStepMenu: NSViewRepresentable {
    let label: String
    let titles: [String]
    @Binding var selection: Int
    let step: (Int) -> Void

    func makeNSView(context: Context) -> NSSegmentedControl {
        let control = SpotSegmentedControl(labels: ["", "", ""], trackingMode: .momentary, target: context.coordinator, action: #selector(Press.press(_:)))
        control.borderShape = .capsule
        control.setImage(NSImage(systemSymbolName: "chevron.left", accessibilityDescription: "Previous \(label)"), forSegment: 0)
        control.setImage(NSImage(systemSymbolName: "chevron.right", accessibilityDescription: "Next \(label)"), forSegment: 2)
        control.setToolTip("Previous \(label)", forSegment: 0)
        control.setToolTip("Next \(label)", forSegment: 2)
        control.setShowsMenuIndicator(true, forSegment: 1)
        for axis in [NSLayoutConstraint.Orientation.horizontal, .vertical] {
            control.setContentHuggingPriority(.required, for: axis)
            control.setContentCompressionResistancePriority(.required, for: axis)
        }
        return control
    }

    func updateNSView(_ control: NSSegmentedControl, context: Context) {
        context.coordinator.menu = self
        let title = titles.indices.contains(selection) ? titles[selection] : ""
        if control.label(forSegment: 1) != title {
            control.setLabel(title, forSegment: 1)
        }
        let items = control.menu(forSegment: 1)?.items
        if items?.map(\.title) != titles || items?.firstIndex(where: { $0.state == .on }) != selection {
            let menu = NSMenu()
            for (index, title) in titles.enumerated() {
                let item = NSMenuItem(title: title, action: #selector(Press.pick(_:)), keyEquivalent: "")
                item.target = context.coordinator
                item.tag = index
                item.state = index == selection ? .on : .off
                menu.addItem(item)
            }
            control.setMenu(menu, forSegment: 1)
        }
        control.setAccessibilityLabel(label)
    }

    func makeCoordinator() -> Press {
        Press(menu: self)
    }

    @MainActor final class Press: NSObject {
        var menu: SpotStepMenu

        init(menu: SpotStepMenu) {
            self.menu = menu
        }

        @objc func press(_ control: NSSegmentedControl) {
            switch control.selectedSegment {
            case 0: menu.step(-1)
            case 2: menu.step(1)
            default: pop(control)
            }
        }

        private func pop(_ control: NSSegmentedControl) {
            guard let items = control.menu(forSegment: 1), let window = control.window else { return }
            let point = control.convert(window.mouseLocationOutsideOfEventStream, from: nil)
            items.popUp(positioning: items.items.first { $0.state == .on }, at: NSPoint(x: point.x, y: control.bounds.midY), in: control)
        }

        @objc func pick(_ item: NSMenuItem) {
            menu.selection = item.tag
        }
    }
}
