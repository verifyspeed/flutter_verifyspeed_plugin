import VerifySpeed_IOS
import XCTest

@testable import flutter_verifyspeed_plugin

/// Uses the real SDK, only with input that it refuses by itself, so nothing is sent to a server.
@MainActor
final class RealSdkGatewayTests: XCTestCase {
    private final class Listener: VerifySpeedListener {
        let done: (Result<String, Error>) -> Void

        init(done: @escaping (Result<String, Error>) -> Void) { self.done = done }

        func onSuccess(token: String) { done(.success(token)) }

        func onFail(error: VerifySpeedError) { done(.failure(error)) }
    }

    private let gateway = RealSdkGateway()

    override func setUp() async throws {
        gateway.setCrashReporting(false)
        gateway.cancel(verificationKey: nil)
    }

    /// The result of a call, which must come exactly once.
    private func result<T>(
        of call: (@escaping (Result<T, Error>) -> Void) -> Void
    ) -> Result<T, Error>? {
        let answered = expectation(description: "answered")
        var result: Result<T, Error>?

        call {
            result = $0
            answered.fulfill()
        }
        wait(for: [answered], timeout: 5)

        return result
    }

    private func errorType<T>(_ result: Result<T, Error>?) -> VerifySpeedErrorType? {
        if case .failure(let error) = result { return (error as? VerifySpeedError)?.type }

        return nil
    }

    func testTheVersionIsTheOneOfTheSdk() {
        XCTAssertEqual(gateway.version, VerifySpeed.version)
    }

    func testAnEmptyClientKeyIsReported() {
        let result = result { self.gateway.initialize(clientKey: " ", done: $0) }

        XCTAssertEqual(errorType(result), .clientKeyNotSet)
    }

    func testAnEmptyCodeIsReported() {
        let result = result { self.gateway.validateOtp(" ", verificationKey: "key", done: $0) }

        XCTAssertEqual(errorType(result), .invalidOtp)
    }

    func testABadLinkIsReportedWithoutShowingIt() {
        let result = result { done in
            self.gateway.startDeepLink(
                "private text",
                verificationKey: "key",
                redirectToStore: false,
                listener: Listener(done: done)
            )
        }

        XCTAssertEqual(errorType(result), .invalidDeepLink)

        if case .failure(let error) = result {
            XCTAssertEqual(error.pigeonError.message?.contains("private"), false)
        }
    }

    func testThereIsNothingToContinue() throws {
        let result = result { self.gateway.checkInterruptedSession(done: $0) }

        XCTAssertEqual(try result?.get(), .notFound)
    }
}
