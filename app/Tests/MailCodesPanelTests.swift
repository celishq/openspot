import XCTest
@testable import OpenspotCore

@MainActor
final class MailCodesPanelTests: PanelCase {
    private let board = FakeClipboard(text: "before")
    private let address = String(repeating: "y", count: 52)

    private func open() async throws {
        try FileManager.default.copyItem(at: Repo.spot("mail-codes"), to: spots.appendingPathComponent("mail-codes.spot"))
        _ = try model.files.config.change { $0.set(setting: "channels", of: "mail-codes", to: self.address) }
        takeCalls(mac: Mac(clipboard: board))
        await model.reload()
        model.runs.allowSchedule(of: "mail-codes")
    }

    func testAnEmailToAChannelShowsItsCodeAndAClickCopiesItAsASecret() async throws {
        try await open()
        let now = Date()
        let email = GiftMessage(id: "1", kind: 14, sender: "s1", createdAt: Int(now.timeIntervalSince1970), tags: [["from", "noreply@notify.cloudflare.com"], ["subject", "Your code"]], content: "Your code is 482913.")
        let delivery = try XCTUnwrap(model.runs.deliver(ChannelMessage(email, version: "v1", in: address, named: "Codes", expires: nil)))
        let isTaken = await delivery.value
        XCTAssertTrue(isTaken)
        let toast = try XCTUnwrap(model.toasts.queue.first)
        XCTAssertEqual(toast.note.words, "482 913")
        XCTAssertEqual(toast.note.lines.detail, "cloudflare.com. Click to copy.")

        model.press(toast.note, of: "mail-codes")

        try await wait("the copy") { self.board.lent == ["482913"] }
        XCTAssertEqual(ClipboardContents.secretTypes.subtracting(board.types()), [])
        try await wait("the end of each call") { self.model.runsByID["mail-codes"]?.calls.isEmpty == true }
        XCTAssertFalse(model.toasts.queue.contains { $0.note.kind == .failure })

        model.runsByID["mail-codes"]?.trigger(Message("copy", inputs: [.init(key: "openspot.item", value: "s1")]), key: "again")
        try await wait("the second copy") { self.board.lent.count == 2 }
        try await wait("the end of the second call") { self.model.runsByID["mail-codes"]?.calls.isEmpty == true }
        model.runs.quit()

        XCTAssertEqual(board.text(), "")
    }
}
