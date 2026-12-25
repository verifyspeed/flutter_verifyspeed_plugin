import XCTest

@testable import flutter_verifyspeed_plugin

final class RunnerTests: XCTestCase {
    func testVersionOfTheSdk() throws {
        XCTAssertTrue(try FlutterVerifyspeedPlugin().nativeSdkVersion().hasPrefix("2.0.0"))
    }
}
