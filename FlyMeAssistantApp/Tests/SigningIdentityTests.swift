import XCTest
@testable import FlyMeAssistant

final class SigningIdentityTests: XCTestCase {
    func testExtractsAccountAndTeamFromDevelopmentIdentity() {
        let identity = SigningIdentity(
            hash: String(repeating: "A", count: 40),
            displayName: "Apple Development: Example User (TEAM123456)"
        )

        XCTAssertEqual(identity.accountName, "Example User")
        XCTAssertEqual(identity.teamIdentifier, "TEAM123456")
    }

    func testIdentityWithoutTeamRemainsUsable() {
        let identity = SigningIdentity(
            hash: String(repeating: "B", count: 40),
            displayName: "Apple Development: Example User"
        )

        XCTAssertEqual(identity.accountName, "Example User")
        XCTAssertNil(identity.teamIdentifier)
    }
}
