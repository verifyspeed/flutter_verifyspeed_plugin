import Flutter
import VerifySpeed_IOS
import XCTest

@testable import flutter_verifyspeed_plugin

@MainActor
final class VerificationCoordinatorTests: XCTestCase {
    private final class Call {
        var replies: [Result<String, Error>] = []
        var pendingCount = 0

        var token: String? { replies.count == 1 ? try? replies[0].get() : nil }
        var error: PigeonError? { replies.count == 1 ? replies[0].pigeonError : nil }
    }

    private final class Check {
        var replies: [Result<SessionMessage, Error>] = []

        var message: SessionMessage? { replies.count == 1 ? try? replies[0].get() : nil }
        var error: PigeonError? { replies.count == 1 ? replies[0].pigeonError : nil }
    }

    private final class Engine {}

    private let sdk = FakeSdkGateway()
    private let engine = Engine()
    private let otherEngine = Engine()
    private var now: TimeInterval = 1_000
    private lazy var coordinator = VerificationCoordinator(
        sdk: sdk,
        clock: { [unowned self] in now }
    )

    private var listener: VerifySpeedListener { sdk.starts[sdk.starts.count - 1].listener }

    @discardableResult
    private func start(
        key: String = "key",
        link: String = "whatsapp://send",
        owner: AnyObject? = nil,
        redirectToStore: Bool = true,
        onReply: @escaping () -> Void = {}
    ) -> Call {
        let call = Call()

        coordinator.start(
            owner: owner ?? engine,
            deepLink: link,
            verificationKey: key,
            redirectToStore: redirectToStore,
            onPending: { call.pendingCount += 1 },
            reply: {
                call.replies.append($0)
                onReply()
            }
        )

        return call
    }

    @discardableResult
    private func check(owner: AnyObject? = nil) -> Check {
        let check = Check()

        coordinator.check(owner: owner ?? engine) { check.replies.append($0) }

        return check
    }

    private func error(
        _ type: VerifySpeedErrorType,
        code: String? = nil,
        status: Int? = nil
    ) -> VerifySpeedError {
        VerifySpeedError(message: "text", type: type, code: code, httpStatus: status)
    }

    private func completed(_ token: String = "token", _ key: String = "key") -> SessionMessage {
        SessionMessage(state: .completed, token: token, verificationKey: key)
    }

    private func keepToken() {
        start()
        coordinator.abandon(owner: engine)
        listener.onSuccess(token: "token")
    }

    // MARK: - Results

    func testATokenIsRepliedOnceAlsoIfTheSdkReportsTwice() {
        let call = start()

        listener.onSuccess(token: "token")
        listener.onSuccess(token: "token")
        listener.onFail(error: error(.network))

        XCTAssertEqual(call.token, "token")
    }

    func testTheInputReachesTheSdk() {
        start(key: "key", link: "tg://resolve", redirectToStore: true)
        start(key: "key", link: "tg://resolve", redirectToStore: false)

        XCTAssertEqual(sdk.starts.map(\.deepLink), ["tg://resolve", "tg://resolve"])
        XCTAssertEqual(sdk.starts.map(\.verificationKey), ["key", "key"])
        XCTAssertEqual(sdk.starts.map(\.redirectToStore), [true, false])
    }

    func testPendingIsForwardedEachTimeAndTheTokenStillArrives() {
        let call = start()

        listener.onPending()
        listener.onPending()
        listener.onSuccess(token: "token")
        listener.onPending()

        XCTAssertEqual(call.pendingCount, 2)
        XCTAssertEqual(call.token, "token")
    }

    func testAFailureKeepsItsTypeMessageCodeAndStatus() {
        let call = start()

        listener.onFail(error: error(.rateLimited, code: "A1", status: 429))

        XCTAssertEqual(call.error?.code, "RateLimited")
        XCTAssertEqual(call.error?.message, "text")
        XCTAssertEqual(call.error?.values, ["code": "A1", "httpStatus": 429])
    }

    func testTheUserCanDeclineToOpenTheMessenger() {
        let call = start()

        listener.onFail(error: error(.userCancelled))

        XCTAssertEqual(call.error?.code, "UserCancelled")
    }

    func testAnUnexpectedErrorShowsItsTypeButNotItsContent() {
        struct OtherError: Error { let text: String }

        let error = OtherError(text: "private").pigeonError

        XCTAssertEqual(error.code, "Unknown")
        XCTAssertEqual(error.message, "OtherError")
    }

    // MARK: - One verification at a time

    func testANewVerificationEndsTheOldOneAlsoOfAnotherEngine() {
        let old = start(key: "old", owner: otherEngine)
        let new = start(key: "new")

        XCTAssertEqual(old.error?.code, "Cancelled")
        XCTAssertEqual(sdk.cancelled, ["old"])

        listener.onSuccess(token: "token")

        XCTAssertEqual(new.token, "token")
    }

    func testADoubleTapEndsTheFirstCallButDoesNotCancelInTheSdk() {
        let first = start()
        let second = start()

        XCTAssertEqual(first.error?.code, "Cancelled")
        XCTAssertEqual(sdk.cancelled, [])

        listener.onSuccess(token: "token")

        XCTAssertEqual(second.token, "token")
    }

    func testTheSameKeyWithAnotherLinkIsCancelledInTheSdk() {
        start(link: "whatsapp://a")
        start(link: "whatsapp://b")

        XCTAssertEqual(sdk.cancelled, ["key"])
    }

    func testABadLinkWhileAnotherVerificationRunsLeavesNothingOpen() {
        let old = start(key: "old")
        let new = start(key: "new", link: "bad")

        listener.onFail(error: error(.invalidDeepLink))

        XCTAssertEqual(old.error?.code, "Cancelled")
        XCTAssertEqual(new.error?.code, "InvalidDeepLink")
        XCTAssertEqual(sdk.cancelled, ["old"])
    }

    func testALateResultOfAReplacedVerificationIsIgnored() {
        let old = start(key: "old")
        let oldListener = listener
        let new = start(key: "new")

        oldListener.onPending()
        oldListener.onSuccess(token: "old token")

        XCTAssertEqual(old.error?.code, "Cancelled")
        XCTAssertEqual(old.pendingCount, 0)
        XCTAssertEqual(new.replies.count, 0)
        XCTAssertEqual(check().replies.count, 0)
        XCTAssertEqual(sdk.searches.count, 1)
    }

    func testAReplyThatStartsANewVerificationDoesNotDisturbIt() {
        var next: Call?

        start(key: "first", onReply: { next = self.start(key: "second") })
        listener.onFail(error: error(.verificationFailed))
        listener.onSuccess(token: "token")

        XCTAssertEqual(next?.token, "token")
    }

    // MARK: - Cancel

    func testCancelWithoutAKeyOrWithTheSameKeyEndsTheCall() {
        let keys: [(String?, String?)] = [(nil, nil), ("key", "key"), (" key\n", "key")]

        for (key, expected) in keys {
            let call = start()

            coordinator.cancel(verificationKey: key)

            XCTAssertEqual(call.error?.code, "Cancelled")
            XCTAssertEqual(sdk.cancelled.last, .some(expected))
        }
    }

    func testCancelWithAnotherKeyOrAnEmptyOneDoesNotEndTheCall() {
        let call = start()

        coordinator.cancel(verificationKey: "other")
        coordinator.cancel(verificationKey: " ")

        XCTAssertEqual(call.replies.count, 0)
        XCTAssertEqual(sdk.cancelled, ["other"])

        listener.onSuccess(token: "token")

        XCTAssertEqual(call.token, "token")
    }

    func testAKeyThatIsNotRunningIsStillCancelledInTheSdk() {
        coordinator.cancel(verificationKey: "key")

        XCTAssertEqual(sdk.cancelled, ["key"])
    }

    // MARK: - Results that nobody waits for

    func testAbandonDoesNotReplyAndKeepsALaterTokenForOneCheck() {
        let call = start()

        coordinator.abandon(owner: engine)
        listener.onPending()
        listener.onSuccess(token: "token")

        XCTAssertEqual(call.replies.count, 0)
        XCTAssertEqual(call.pendingCount, 0)
        XCTAssertEqual(check(owner: otherEngine).message, completed())
        XCTAssertEqual(check().replies.count, 0)
        XCTAssertEqual(sdk.searches.count, 1)
    }

    func testAnEngineThatIsGoneWithoutTellingLosesNoToken() {
        var gone: Engine? = Engine()
        let call = start(owner: gone)

        gone = nil
        listener.onPending()
        listener.onSuccess(token: "token")

        XCTAssertEqual(call.replies.count, 0)
        XCTAssertEqual(call.pendingCount, 0)
        XCTAssertEqual(check().message, completed())
    }

    func testAFinalFailureIsKeptToo() {
        start()
        coordinator.abandon(owner: engine)
        listener.onFail(error: error(.verificationTimedOut, code: "A1", status: 400))

        let kept = check().error

        XCTAssertEqual(kept?.code, "VerificationTimedOut")
        XCTAssertEqual(kept?.values, ["code": "A1", "httpStatus": 400])
    }

    func testAFailureThatCanBeContinuedIsNotKept() {
        for type in [VerifySpeedErrorType.network, .server, .rateLimited] {
            start()
            coordinator.abandon(owner: engine)
            listener.onFail(error: error(type))
            sdk.searches = []

            check()

            XCTAssertEqual(sdk.searches.count, 1, type.name)
        }
    }

    func testAbandonDoesNotTouchTheVerificationOfAnotherEngine() {
        let call = start()

        coordinator.abandon(owner: otherEngine)
        listener.onSuccess(token: "token")

        XCTAssertEqual(call.token, "token")
    }

    func testAKeptResultIsThereFor5Minutes() {
        keepToken()
        now += 5 * 60

        XCTAssertEqual(check().message, completed())

        keepToken()
        now += 5 * 60 + 1

        XCTAssertEqual(check().replies.count, 0)
    }

    func testAKeptResultIsDroppedByANewStartAndByAMatchingCancel() {
        keepToken()
        start(key: "new")

        XCTAssertEqual(check().replies.count, 0)

        for key in [nil, "key"] {
            keepToken()
            coordinator.cancel(verificationKey: key)

            XCTAssertEqual(check().replies.count, 0)
        }
    }

    func testAKeptResultSurvivesTheCancelOfAnotherKey() {
        keepToken()
        coordinator.cancel(verificationKey: "other")

        XCTAssertEqual(check().message, completed())
    }

    // MARK: - Check

    func testCheckGivesWhatTheSdkFound() {
        let end = Date(timeIntervalSince1970: 1.5)
        let answers: [(InterruptedSession, SessionMessage)] = [
            (.completed(token: "token", verificationKey: "key"), completed()),
            (
                .pending(
                    deepLink: "link",
                    verificationKey: "key",
                    methodName: "method",
                    expiresAt: end
                ),
                SessionMessage(
                    state: .pending,
                    deepLink: "link",
                    methodName: "method",
                    verificationKey: "key",
                    expiresAtMillis: 1500
                )
            ),
            (
                .pending(deepLink: nil, verificationKey: "key", methodName: nil, expiresAt: end),
                SessionMessage(state: .pending, verificationKey: "key", expiresAtMillis: 1500)
            ),
            (.notFound, SessionMessage(state: .notFound)),
        ]

        for (answer, message) in answers {
            let check = check()

            sdk.searches.last?(.success(answer))

            XCTAssertEqual(check.message, message)
        }
    }

    func testCheckGivesTheFailureOfTheSdk() {
        let check = check()

        sdk.searches.last?(.failure(error(.network)))

        XCTAssertEqual(check.error?.code, "Network")
    }

    func testAResultThatIsKeptDuringACheckAnswersIt() {
        start()
        coordinator.abandon(owner: engine)

        let check = check()

        listener.onSuccess(token: "token")
        sdk.searches.last?(.success(.notFound))

        XCTAssertEqual(check.message, completed())
    }

    func testATokenFromTheSdkIsGivenFirstAndAKeptOneStaysForTheNextCheck() {
        let first = check(owner: otherEngine)

        keepToken()
        sdk.searches.last?(.success(.completed(token: "old token", verificationKey: "old")))

        XCTAssertEqual(first.message, completed("old token", "old"))
        XCTAssertEqual(check().message, completed())
    }

    func testAnOlderTokenThatNobodyWaitsForDoesNotReplaceAKeptOne() {
        check()
        keepToken()
        sdk.searches.last?(.success(.completed(token: "old token", verificationKey: "old")))

        XCTAssertEqual(check().message, completed())
    }

    func testATokenForACheckThatNobodyWaitsForIsKept() {
        let first = check()

        coordinator.abandon(owner: engine)
        sdk.searches.last?(.success(.completed(token: "token", verificationKey: "key")))

        XCTAssertEqual(first.replies.count, 0)
        XCTAssertEqual(check(owner: otherEngine).message, completed())
    }

    func testAFinalFailureForACheckThatNobodyWaitsForIsKept() {
        check()
        coordinator.abandon(owner: engine)
        sdk.searches.last?(.failure(error(.verificationFailed, code: "A1", status: 400)))

        let kept = check(owner: otherEngine).error

        XCTAssertEqual(kept?.code, "VerificationFailed")
        XCTAssertEqual(kept?.values, ["code": "A1", "httpStatus": 400])
    }

    func testACheckThatFailedWithoutEndingTheVerificationIsNotKept() {
        for type in [VerifySpeedErrorType.network, .server, .unknown] {
            check()
            coordinator.abandon(owner: engine)
            sdk.searches.last?(.failure(error(type)))

            XCTAssertEqual(check(owner: otherEngine).replies.count, 0, type.name)
        }
    }

    func testAFailureThatIsKeptWithoutItsKeyIsDroppedByAnyCancel() {
        check()
        coordinator.abandon(owner: engine)
        sdk.searches.last?(.failure(error(.verificationFailed)))

        coordinator.cancel(verificationKey: "key")

        XCTAssertEqual(check(owner: otherEngine).replies.count, 0)
    }

    func testAnAnswerFromBeforeANewStartIsNotKept() {
        check()
        start(key: "new", owner: otherEngine)
        coordinator.abandon(owner: engine)
        sdk.searches.last?(.success(.completed(token: "old token", verificationKey: "old")))

        XCTAssertEqual(check(owner: otherEngine).replies.count, 0)
        XCTAssertEqual(sdk.searches.count, 2)
    }
}

extension Result {
    var pigeonError: PigeonError? {
        if case .failure(let error) = self { return error as? PigeonError }

        return nil
    }
}

extension PigeonError {
    /// The details, as Flutter sends them to Dart.
    var values: NSDictionary? {
        let codec = FlutterStandardMessageCodec.sharedInstance()

        return codec.decode(codec.encode(details)) as? NSDictionary
    }
}
