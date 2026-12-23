extension SpotRun {
    var hasAnswer: Bool {
        shownAnswer?.time != nil
    }

    func expireAnswer() {
        shownAnswer?.time = nil
        settle()
    }

    func dropAnswer() {
        shownAnswer = nil
        settle()
    }

    func renewAnswer(from input: SearchRowsInput?) {
        if let input { shownAnswer?.input = input }
        shownAnswer?.time = runs.clock.now()
        settle()
    }
}
