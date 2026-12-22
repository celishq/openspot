import OpenspotCore

extension SettingsBook {
    func copyPublicKey() {
        try? SpotClipboard().copy(text: account?.npub ?? "")
        say("Copied your public key")
    }

    func copyAccountID() {
        try? SpotClipboard().copy(text: account?.id ?? "")
        say("Copied your account ID")
    }
}
