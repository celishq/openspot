extension Spot {
    var lackedMacOS: MacVersion? {
        self.neededMacOS > MacVersion.thisMac ? self.neededMacOS : nil
    }

    var macOSRefusal: String? {
        lackedMacOS.map { "\(self.name) needs macOS \($0), and this Mac has macOS \(MacVersion.thisMac)." }
    }
}
