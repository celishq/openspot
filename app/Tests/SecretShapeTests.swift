import XCTest
@testable import OpenspotCore

final class SecretShapeTests: XCTestCase {
    func testAKeyATokenACardAnIBANAndAPrivateKeyAreSecrets() {
        let secrets = [
            "sk_" + "live_51HxQ2bL8xY0aBcDeFgHiJkLmNoP",
            "ghp" + "_16C7e42F292c6912E7710c838347Ae178B4a",
            "xox" + "b-123456789012-1234567890123-AbCdEfGhIjKlMnOpQrStUvWx",
            "AKIA" + "IOSFODNN7EXAMPLE",
            "sk-ant-api03-AbCdEfGhIjKlMnOpQrStUvWxYz0123456789",
            "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0In0.dozjgNryP4J3jVmNHl0w5N_XgL0n3I9PlFUP0THsR8U",
            "4242 4242 4242 4242",
            "GB82 WEST 1234 5698 7654 32",
            "-----BEGIN OPENSSH " + "PRIVATE KEY-----\nb3BlbnNzaC1rZXktdjEAAAAA\n-----END OPENSSH PRIVATE KEY-----",
        ]

        XCTAssertEqual(secrets.filter { !SecretShape.holds($0) }, [])
    }

    func testANearMissIsNoSecret() {
        let plain = [
            "sk_live_ is the prefix of a Stripe key",
            "4242 4242 4242 4241",
            "GB82 WEST 1234 5698 7654 33",
            "Rua Augusta 24, 1100-053 Lisboa",
            "https://github.com/ghp_project",
            "123456",
            "AKIA",
        ]

        XCTAssertEqual(plain.filter(SecretShape.holds), [])
    }

    func testTheMaskKeepsTheStartAndTheEnd() {
        XCTAssertEqual(SecretShape.mask("sk_" + "live_51HxQ2bL8xY0aBcDeFgHiJkLmNoP"), "sk_l••••••NoP")
        XCTAssertEqual(SecretShape.mask("4242 4242 4242 4242"), "•••• 4242")
    }
}
