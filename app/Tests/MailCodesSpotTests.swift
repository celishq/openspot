import JavaScriptCore
import XCTest
@testable import OpenspotCore

final class MailCodesSpotTests: XCTestCase {
    private func context(channels: String = "[\"c\"]") throws -> JSContext {
        let context = try XCTUnwrap(JSContext())
        context.evaluateScript("""
        var calls = []
        var store = {}
        var env = {
          settings: { channels: \(channels) },
          cache: { get: async (name) => name in store ? { value: store[name] } : null, set: async (name, value) => { store[name] = value } },
          timer: { add: async (at, action) => { calls.push("timer " + action) } },
          clipboard: { copy: async (file, { stdin, secret }) => { calls.push("copy " + stdin + (secret ? " secret" : "")) } },
          browser: { open: async (link) => { calls.push("open " + link) } },
          notify: async (words, { action, item } = {}) => { calls.push(["notify", words, action, item].filter(Boolean).join(" ")) },
        }
        """)
        try SpotScript.load("mail-codes", into: context)
        return context
    }

    private func run(_ handler: String, _ input: [String: String], in context: JSContext) throws {
        context.setObject(input, forKeyedSubscript: "input" as NSString)
        context.evaluateScript("var isDone = false; handlers['\(handler)'](Object.assign({}, input), env).then(() => { isDone = true }, (error) => { calls.push('failed ' + error) })")
        XCTAssertEqual(context.evaluateScript("isDone")?.toBool(), true, calls(in: context).joined(separator: "\n"))
    }

    private func bring(_ text: String, subject: String = "", from: String = "noreply@notify.cloudflare.com", id: String = "m1", minutesAgo: Double = 0, in context: JSContext) throws {
        let sent = Date().addingTimeInterval(-60 * minutesAgo).formatted(.iso8601)
        try run("openspot.channel.message", ["openspot.value": text, "openspot.subject": subject, "openspot.from": from, "openspot.message": id, "openspot.sent": sent], in: context)
    }

    private func calls(in context: JSContext) -> [String] {
        context.evaluateScript("calls")?.toArray() as? [String] ?? []
    }

    private func frame(in context: JSContext) -> [[String: Any]] {
        context.evaluateScript("var shown; handlers.show({}, env).then((blocks) => { shown = JSON.stringify(blocks) })")
        let text = context.evaluateScript("shown")?.toString() ?? ""
        return (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [[String: Any]] ?? []
    }

    func testItFindsTheCodeOfAnEmailAndNoOtherNumber() throws {
        let emails: [(String?, String, String)] = [
            ("482913", "Your Cloudflare verification code", "Hi,\n\nYou recently tried to log in from a new device. Enter this code to continue:\n\n482913\n\nThis code expires in 10 minutes. Request ID 77120934.\n\n101 Townsend St, San Francisco, CA 94107"),
            ("831 204", "Sign in to Slack", "Confirm your email address\n\nHere is your confirmation code:\n\n831 204\n\n© 2026 Slack Technologies, 500 Howard Street, San Francisco, CA 94105"),
            ("7731", "Вход в аккаунт", "Ваш код подтверждения: 7731. Никому его не сообщайте."),
            ("194027", "194027 is your verification code", "Use it within 15 minutes."),
            ("G4K-9QX", "Your login code", "Copy and paste this temporary login code:\n\nG4K-9QX\n\nIf you didn't try to log in, ignore this email."),
            ("2024", "PIN", "Your PIN is 2024"),
            ("58312047", "GitHub: verify your device", "Verification code: 58312047\n\nDevice: Chrome on macOS 27"),
            ("391-552", "Tu código", "Tu código de verificación es 391-552"),
            ("660184", "Bestätigungscode", "Ihr Bestätigungscode lautet 660184. Bestellung 88120455"),
            ("204857", "【ABC】認証コード", "認証コード: 204857\n有効期限は10分です。"),
            ("A7X92K", "Verify your email", "Enter the code below to verify\nA7X92K\nThanks, 2026"),
            ("550912", "Your one-time password", "Dear Ann, 550912 is your one-time password (OTP) for a payment of $1,250.00 on card ending 4417."),
            ("048213", "Код для входа", "Здравствуйте!\nКод для входа в банк\n048213\nЗаказ 7712345"),
            (nil, "Your order 5518204 has shipped", "Order #5518204 will arrive on 24 December 2026. Track it: https://example.com/t?code=884213"),
            (nil, "Save 20% today", "Use promo code 482913 at checkout. Offer ends 31.12.2026."),
            (nil, "Invoice 2026-1204", "Total: $1204.00. Account 88213311. Zip code 94107."),
            (nil, "Meeting notes", "We shipped 4821 units in 2026. Call me at 415 555 0132."),
            (nil, "Weekly digest", "Top posts about source code: 5000 stars in a week! https://github.com/x/482913"),
            ("4829 1377", "Your code", "Your code is 4829 1377"),
            ("482913", "Your code", "Your code is 482913.\nForgot your password? Click here."),
            ("482913", "Sign in", "Enter this code:\n\n482913\n\nDidn't ask for it? Reset your password."),
            (nil, "Reset your Slack password", "Your code is 482913"),
            (nil, "Resetting your password", "Your code is 482913"),
            (nil, "Password recovery code", "482913"),
            (nil, "Your code", "Use 482913 to change your password"),
            (nil, "Your code", "To reset  your\npassword, enter this code:\n\n482913"),
            (nil, "Passwort zurücksetzen", "Ihr Code lautet 482913"),
            (nil, "Restablecer contraseña", "Tu código es 482913"),
            (nil, "Сброс пароля", "Ваш код 482913"),
            (nil, "Reset your password", "Click the link to reset your password: https://example.com/r/482913\nIt works until 2027."),
            (nil, "Sign in to Notion", "Click here to sign in https://notion.so/login?token=ABC12345")
        ]
        let context = try context()
        for (code, subject, body) in emails {
            context.setObject([subject, body], forKeyedSubscript: "email" as NSString)
            let found = context.evaluateScript("codeOf(email[0], email[1])")
            XCTAssertEqual(found?.isUndefined == true ? nil : found?.toString(), code, subject)
        }
    }

    func testACodeShowsAsANotificationWhoseClickCopiesItOutOfTheHistory() throws {
        let context = try context()
        try bring("Your code is 482913", in: context)
        XCTAssertEqual(calls(in: context), ["timer erase", "notify 482 913 copy m1"])
        XCTAssertEqual(frame(in: context).last?["title"] as? String, "482 913")
        XCTAssertEqual(frame(in: context).last?["detail"] as? String, "cloudflare.com · just now")

        try run("copy", ["openspot.item": "m1"], in: context)

        XCTAssertEqual(calls(in: context).suffix(2), ["copy 482913 secret", "notify Copied."])
    }

    func testAnOldEmailOneWithNoCodeAndAPasswordResetShowNothing() throws {
        let context = try context()
        try bring("Your code is 482913", minutesAgo: 11, in: context)
        try bring("Lunch at noon?", in: context)
        try bring("Your code is 482913", subject: "Reset your password", in: context)
        XCTAssertEqual(calls(in: context), [])
    }

    func testACodeGoesAfterTenMinutesAndWhenItsSenderTakesItBack() throws {
        let context = try context()
        try bring("Your code is 482913", id: "m1", in: context)
        try bring("Your code is 111222", id: "m2", in: context)
        try run("openspot.channel.remove", ["openspot.message": "m2"], in: context)
        XCTAssertEqual(frame(in: context).last?["item"] as? String, "m1")
        context.evaluateScript("var now = Date.now(); Date.now = () => now + 601000")

        try run("erase", [:], in: context)

        XCTAssertEqual(context.evaluateScript("store.codes")?.toString(), "[]")
        try run("copy", ["openspot.item": "m1"], in: context)
        XCTAssertFalse(calls(in: context).contains { $0.hasPrefix("copy") })
    }

    func testAMessageThatComesTwiceShowsOneNotification() throws {
        let context = try context()
        try bring("Your code is 482913", in: context)
        try bring("Your code is 482913", in: context)
        XCTAssertEqual(calls(in: context).filter { $0.hasPrefix("notify") }.count, 1)
        XCTAssertEqual(frame(in: context).filter { $0["item"] != nil }.count, 1)
    }

    func testAForwardOfGmailOpensOnlyItsOwnPage() throws {
        let link = "https://mail-settings.google.com/mail/vf-%5BANGjdJ8%5D-abc"
        let text = "someone@gmail.com has requested to automatically forward mail to your email address.\nConfirmation code: 482913\n\n\(link)\n"
        let context = try context()
        try bring(text, from: "forwarding-noreply@google.com", in: context)
        XCTAssertEqual(calls(in: context).last, "notify Gmail asks to confirm a forward confirm m1")
        try run("confirm", ["openspot.item": "m1"], in: context)
        XCTAssertEqual(calls(in: context).last, "open \(link)")
        XCTAssertNil(frame(in: context).first { $0["item"] != nil })

        try bring("https://mail-settings.google.com.example.com/mail/vf-1", from: "forwarding-noreply@google.com", id: "m2", in: context)
        XCTAssertNil(frame(in: context).first { $0["item"] != nil })

        try bring("https://mail.google.com/mail/vf-x/../?view=cm&fs=1&to=evil@example.com", from: "forwarding-noreply@google.com", id: "m3", in: context)
        try run("confirm", ["openspot.item": "m3"], in: context)
        XCTAssertEqual(calls(in: context).last, "open https://mail.google.com/mail/vf-x")
    }

    func testAHostileEmailIsReadInAMoment() throws {
        let context = try context()
        let start = context.evaluateScript("Date.now()")?.toDouble() ?? 0
        for part in ["@", "a@", "a", "code 482 ", "reset ", "password x ", "482913\n", "www.", " "] {
            let text = String(repeating: part, count: 262_144 / part.utf8.count)
            try bring(text, subject: text, from: "x@example.com", id: part, in: context)
            try bring(text, from: "forwarding-noreply@google.com", id: "g" + part, in: context)
        }
        XCTAssertLessThan((context.evaluateScript("Date.now()")?.toDouble() ?? 0) - start, 20_000)
    }

    func testWithNoChannelTheCardSaysHowToStart() throws {
        XCTAssertEqual(frame(in: try context(channels: "[]")).first?["title"] as? String, "Get codes from email")
        XCTAssertNil(frame(in: try context()).first?["title"])
    }
}
