import Foundation
import LocalAuthentication
import OpenspotCore

@MainActor
final class AccountUnlock {
    private var pass = UnlockPass()
    private let fault: (String) -> Void

    init(fault: @escaping (String) -> Void) {
        self.fault = fault
    }

    func allows(_ reason: String) async -> Bool {
        if pass.covers(reason, at: Date()) { return true }
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            fault("Openspot cannot guard your account key on this Mac. Set a login password or Touch ID in System Settings, then try again.")
            return false
        }
        let passed = (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) == true
        await SpotTouchIDPrompt.waitUntilGone()
        guard passed else { return false }
        pass.pass(reason, at: Date())
        return true
    }
}
