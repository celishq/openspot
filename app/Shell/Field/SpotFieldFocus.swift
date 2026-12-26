import AppKit
import OpenspotCore
import SwiftUI

struct SpotFieldFocus: View {
    let model: SpotsModel
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .onChange(of: model.isShown) { _, isShown in
                guard isShown else {
                    isFocused.wrappedValue = false
                    return
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + MotionTokens.fadeIn) {
                    if model.isShown, model.showsSearch, !model.incomingDrop.openedPanel { isFocused.wrappedValue = true }
                }
            }
            .onChange(of: model.textSelections) {
                DispatchQueue.main.asyncAfter(deadline: .now() + MotionTokens.fadeIn) {
                    if model.isShown, isFocused.wrappedValue { NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil) }
                }
            }
            .onChange(of: model.showsSearch) { _, shows in
                isFocused.wrappedValue = shows
            }
            .onChange(of: model.openSheetID == nil) {
                (NSApp.keyWindow as? SpotsPanel)?.layOutSearch()
            }
            .onChange(of: isFocused.wrappedValue) { _, isFocused in
                if isFocused { showCaret() }
            }
            .onChange(of: model.searchText) { showCaret() }
            .onChange(of: model.isMenuOpen) { _, isOpen in
                if !isOpen, model.isShown, model.showsSearch { isFocused.wrappedValue = true }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { note in
                if note.object is SpotsPanel { takeKeys() }
            }
            .onChange(of: model.isHubOpen) { _, isOpen in
                if !isOpen { takeKeys() }
            }
    }

    private func showCaret() {
        DispatchQueue.main.async {
            if isFocused.wrappedValue { (NSApp.keyWindow as? SpotsPanel)?.showCaret() }
        }
    }

    private func takeKeys() {
        guard model.isShown, model.showsSearch, let panel = NSApp.keyWindow as? SpotsPanel, !(panel.firstResponder is NSText) else { return }
        isFocused.wrappedValue = false
        DispatchQueue.main.async {
            if model.isShown, model.showsSearch { isFocused.wrappedValue = true }
        }
    }
}
