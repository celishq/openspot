import AppKit
import OpenspotCore
import SwiftUI

extension OpenspotApp: PanelTransaction {
    func nextFrame(_ body: @escaping @MainActor () -> Void) {
        frame.run(in: panel?.contentView, body)
    }

    func change(_ motion: PanelMotion?, _ body: () -> Void, completion: @escaping @MainActor () -> Void) {
        apply(motion, body, completion: completion, removal: nil)
    }

    func change(_ motion: PanelMotion?, _ body: () -> Void, completion: @escaping @MainActor () -> Void, removal: @escaping @MainActor () -> Void) {
        apply(motion, body, completion: completion, removal: removal)
    }

    func snap(_ body: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        lastChange = transaction
        withTransaction(transaction, body)
    }

    func join(_ body: () -> Void) {
        withTransaction(lastChange, body)
    }

    private func apply(_ motion: PanelMotion?, _ body: () -> Void, completion: @escaping @MainActor () -> Void, removal: (@MainActor () -> Void)?) {
        if case .dock(let isOpen) = motion, let panel {
            snap(body)
            panel.fly(isOpen: isOpen) {
                completion()
                removal?()
            }
            return
        }
        var transaction = Transaction(animation: motion.map(SpotMotion.animation))
        transaction.disablesAnimations = motion == nil
        transaction.addAnimationCompletion(criteria: .logicallyComplete) { MainActor.assumeIsolated { completion() } }
        if let removal {
            transaction.addAnimationCompletion(criteria: .removed) { MainActor.assumeIsolated { removal() } }
        }
        lastChange = transaction
        withTransaction(transaction, body)
    }
}
