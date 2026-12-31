import AppKit
import OpenspotCore

extension SpotsPanel {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.isDisjoint(with: [.option, .control]), let key = event.actionKey else { return super.performKeyEquivalent(with: event) }
        if key == ActionKey(name: "v", isCommand: true), model?.isShown == true, model?.pasteSpot() == true || model?.pasteFormFiles() == true { return true }
        if super.performKeyEquivalent(with: event) { return true }
        guard isKeyWindow, firstResponder is NSText, let item = EditMenu.item(of: key), let action = item.action,
              let target = NSApp.target(forAction: action, to: nil, from: item) as? NSResponder,
              (target as? NSUserInterfaceValidations)?.validateUserInterfaceItem(item) ?? true
        else { return false }
        return NSApp.sendAction(action, to: target, from: item)
    }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .flagsChanged: takeFlags(event)
        case .pressure: takePressure(event)
        case .keyDown: if takeKey(event) { return }
        case .keyUp: model?.releaseKey()
        case .scrollWheel: if takePeekScroll(event) || takeSwipe(event) { return }
        case .rightMouseDown: if takeRightClick(event) { return }
        case .leftMouseDown: if takeFieldPress(event) { return }
        case .leftMouseDragged: if takeDragMove() { return }
        case .leftMouseUp: if endWindowDrag() { return }
        default: break
        }
        if isForceDragging, takeForceDrag(event) { return }
        super.sendEvent(event)
    }

    func takeDrag() {
        guard drag == nil, model?.isShown == true else { return }
        let rest = panelFrame.rest(in: frame)
        let field = SpotTokens.fieldRect(room: 0)
        drag = WindowDrag(screens: ScreenPlace.Screen.all, frame: rest, anchor: CGPoint(x: field.midX, y: rest.height - field.midY), pointer: NSEvent.mouseLocation)
        if guides == nil { guides = SpotScreenGuides.make() }
    }

    func takeDragMove() -> Bool {
        let pointer = NSEvent.mouseLocation
        if drag == nil, let press = dragPress {
            guard hypot(pointer.x - press.x, pointer.y - press.y) >= SpotTokens.windowDragStart else { return true }
            takeDrag()
        }
        guard var moved = drag else { return false }
        let origin = moved.move(to: pointer)
        drag = moved
        apply(panelFrame.moveRest(to: origin, frame: frame))
        panelFrame.keptTop = panelFrame.top(in: frame)
        guides?.show(moved.guides, below: self)
        return true
    }

    @discardableResult
    func endWindowDrag() -> Bool {
        let wasPressed = dragPress != nil
        dragPress = nil
        guard drag != nil else { return wasPressed }
        drag = nil
        guides?.hide()
        keep(panelFrame.keptTop)
        takeRoomBelow()
        return wasPressed
    }

    func takeFlags(_ event: NSEvent) {
        model?.hold(event.keyModifiers)
        if let modifier = tap.take(event.keyModifiers, at: event.timestamp), model?.recording != nil {
            model?.recordTap(modifier)
        }
    }

    func takeKey(_ event: NSEvent) -> Bool {
        tap.spoil()
        guard let model else { return false }
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == [.control, .option, .command], event.charactersIgnoringModifiers == "m" {
            model.toggleSlowMotion()
            return true
        }
        let key = event.actionKey
        if model.recording != nil {
            if event.isARepeat { return true }
            if let key, model.handleKey(key) { return true }
            model.record(code: UInt32(event.keyCode), modifiers: event.keyModifiers)
            return true
        }
        layOutSearch()
        if let key, textKeeps(key) { return false }
        if let key, model.handlePanelKey(key, isPlain: event.modifierFlags.isDisjoint(with: [.option, .control])) { return true }
        return model.takesEveryKey
    }

    func takeRightClick(_ event: NSEvent) -> Bool {
        guard let model, model.isShown else { return false }
        if model.isHubOpen {
            model.openRowMenu(at: windowPoint(of: event))
            return model.menu != nil
        }
        guard !model.isArranging else { return false }
        openMenu(at: event)
        return model.openSheetID == nil || model.menu != nil
    }

    func takeFieldPress(_ event: NSEvent) -> Bool {
        guard let model, model.isShown, !model.isArranging, model.openSheetID == nil, model.query.isEmpty,
              SpotTokens.fieldRect(room: 0).contains(windowPoint(of: event)),
              let view = contentView?.hitTest(event.locationInWindow),
              view is NSText || view is NSTextField
        else { return false }
        dragPress = NSEvent.mouseLocation
        return true
    }

    var searchEditor: NSTextView? {
        guard let text = firstResponder as? NSTextView, let field = text.delegate as? NSTextField, field === searchField else { return nil }
        return text
    }

    func layOutSearch() {
        guard let model, model.showsSearch else { return }
        searchEditor?.keepsOneLine(model.openSheetID != nil)
    }

    func showCaret() {
        searchField = (firstResponder as? NSTextView)?.delegate as? NSTextField
        layOutSearch()
        guard let model, model.showsSearch, let text = searchEditor else { return }
        text.scrollRangeToVisible(text.selectedRange())
    }

    func takeForceDrag(_ event: NSEvent) -> Bool {
        guard let model else { return false }
        switch event.type {
        case .leftMouseDragged:
            model.dragMenu(to: windowPoint(of: event))
        case .leftMouseUp:
            isForceDragging = false
            super.sendEvent(event)
            model.releaseMenu(at: windowPoint(of: event))
            return true
        default: break
        }
        return false
    }

    func takePressure(_ event: NSEvent) {
        defer { pressStage = event.stage }
        guard event.stage == 2, pressStage < 2 else { return }
        openMenu(at: event)
        isForceDragging = model?.menu != nil
    }

    func openMenu(at event: NSEvent) {
        model?.openMenu(at: windowPoint(of: event))
    }

    func windowPoint(of event: NSEvent) -> CGPoint {
        CGPoint(x: event.locationInWindow.x - place.left, y: (contentView?.bounds.height ?? 0) - event.locationInWindow.y - place.top)
    }

    func takePeekScroll(_ event: NSEvent) -> Bool {
        guard let model, model.peekPane.peek != nil, let rect = model.peekPane.rect, let view = contentView else { return false }
        let point = view.convert(event.locationInWindow, from: nil)
        let top = view.isFlipped ? point.y : view.bounds.height - point.y
        guard rect.contains(CGPoint(x: point.x, y: top)) else { return false }
        model.scrollPeek(by: -event.scrollingDeltaY)
        return true
    }

    func takeSwipe(_ event: NSEvent) -> Bool {
        guard let model, event.momentumPhase.isEmpty else { return false }
        let turns = model.hasPages
        guard NSEvent.isSwipeTrackingFromScrollEventsEnabled || turns, model.openSheetID != nil || turns else { return false }
        let phase: FlowSwipe.Phase
        if event.phase.contains(.began) {
            phase = .began
        } else if event.phase.contains(.changed) {
            phase = .changed
        } else if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
            phase = .ended
        } else {
            return false
        }
        let dx = Double(event.scrollingDeltaX) * (event.isDirectionInvertedFromDevice ? 1 : -1)
        switch swipe.take(dx: dx, dy: Double(event.scrollingDeltaY), phase: phase) {
        case .back: return model.swipe(by: -1)
        case .forward: return model.swipe(by: 1)
        case nil: return false
        }
    }
}
