struct FlowStep {
    private(set) var number = 0
    private var landed = -1
    var waitsForPush = false

    var hasLanded: Bool {
        landed == number
    }

    mutating func start() {
        number += 1
    }

    mutating func land() {
        landed = number
    }
}
