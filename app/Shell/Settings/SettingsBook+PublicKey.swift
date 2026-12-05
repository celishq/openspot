import OpenspotCore

extension SettingsBook {
    func copyPublicKey() {
        try? SpotClipboard().copy(text: account?.npub ?? "")
        say("Copied your public key")
    }
}
