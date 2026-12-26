import Flutter
import VerifySpeed_IOS
import XCTest

@testable import flutter_verifyspeed_plugin

@MainActor
final class FlutterVerifyspeedPluginTests: XCTestCase {
    /// Stands for the Dart side of one engine.
    private final class FakeMessenger: NSObject, FlutterBinaryMessenger {
        private(set) var handlers: [String: FlutterBinaryMessageHandler] = [:]
        private(set) var sent: [String] = []

        func send(onChannel channel: String, message: Data?) {
            sent.append(channel)
        }

        func send(
            onChannel channel: String,
            message: Data?,
            binaryReply callback: FlutterBinaryReply? = nil
        ) {
            sent.append(channel)
        }

        func setMessageHandlerOnChannel(
            _ channel: String,
            binaryMessageHandler handler: FlutterBinaryMessageHandler? = nil
        ) -> FlutterBinaryMessengerConnection {
            handlers[channel] = handler

            return 0
        }

        func cleanUpConnection(_ connection: FlutterBinaryMessengerConnection) {}

        /// Calls a function like Dart does, and returns its raw answers.
        func call(_ name: String, _ arguments: [Any?]) -> [[Any?]] {
            let codec = VerifySpeedHostApiSetup.codec
            let channel = "dev.flutter.pigeon.flutter_verifyspeed_plugin.VerifySpeedHostApi.\(name)"
            var answers: [[Any?]] = []

            handlers[channel]?(codec.encode(arguments)) {
                answers.append(codec.decode($0) as? [Any?] ?? [])
            }

            return answers
        }
    }

    private let sdk = FakeSdkGateway()
    private let messenger = FakeMessenger()
    private lazy var coordinator = VerificationCoordinator(sdk: sdk, clock: { 0 })
    private lazy var plugin = attachedPlugin(messenger)

    private var listener: VerifySpeedListener { sdk.starts[sdk.starts.count - 1].listener }

    private func attachedPlugin(_ messenger: FakeMessenger) -> FlutterVerifyspeedPlugin {
        let plugin = FlutterVerifyspeedPlugin(
            messenger: messenger,
            sdk: sdk,
            coordinator: coordinator
        )

        plugin.listen()

        return plugin
    }

    private func verify(
        _ plugin: FlutterVerifyspeedPlugin
    ) -> () -> [Result<String, Error>] {
        var replies: [Result<String, Error>] = []

        plugin.verifyWithDeepLink(
            callId: 7,
            deepLink: "whatsapp://send",
            verificationKey: "key",
            redirectToStore: false
        ) { replies.append($0) }

        return { replies }
    }

    private func check(
        _ plugin: FlutterVerifyspeedPlugin
    ) -> () -> [Result<SessionMessage, Error>] {
        var replies: [Result<SessionMessage, Error>] = []

        plugin.checkInterruptedSession { replies.append($0) }

        return { replies }
    }

    func testTheCallsReachTheSdkAndTheirResultsReachDart() throws {
        _ = plugin
        sdk.methods = .success([MethodModel(methodName: "sms-otp", displayName: "SMS")])

        let methods = messenger.call("initialize", ["client"])
        let token = messenger.call("validateOtp", ["123", "key"])
        let version = messenger.call("nativeSdkVersion", [])

        XCTAssertEqual(messenger.call("cancel", [nil]).count, 1)
        XCTAssertEqual(messenger.call("setCrashReporting", [false]).count, 1)
        XCTAssertEqual(
            methods.first?.first as? [MethodMessage],
            [MethodMessage(methodName: "sms-otp", displayName: "SMS")]
        )
        XCTAssertEqual(token.first?.first as? String, "token")
        XCTAssertEqual(version.first?.first as? String, "2.0.0")
        XCTAssertEqual(sdk.clientKeys, ["client"])
        XCTAssertEqual(sdk.otps, [["123", "key"]])
        XCTAssertEqual(sdk.cancelled, [nil])
        XCTAssertEqual(sdk.crashReporting, [false])
    }

    func testErrorsReachDartWithTheirTypeCodeAndStatus() {
        let error = VerifySpeedError(message: "text", type: .invalidOtp, httpStatus: 400)

        _ = plugin
        sdk.methods = .failure(error)
        sdk.otpResult = .failure(error)

        for answers in [
            messenger.call("initialize", ["client"]),
            messenger.call("validateOtp", ["123", "key"]),
        ] {
            XCTAssertEqual(answers.count, 1)
            XCTAssertEqual(answers.first?[0] as? String, "InvalidOtp")
            XCTAssertEqual(answers.first?[1] as? String, "text")
            XCTAssertEqual(
                answers.first?[2] as? NSDictionary,
                ["code": NSNull(), "httpStatus": 400]
            )
        }
    }

    func testAVerificationReachesTheSdkAndItsTokenReachesDart() {
        let replies = verify(plugin)

        XCTAssertEqual(sdk.starts.first?.redirectToStore, false)
        XCTAssertEqual(replies().count, 0)

        listener.onSuccess(token: "token")

        XCTAssertEqual(try? replies().first?.get(), "token")
    }

    func testDartIsToldThatTheMessageHasNotArrivedYet() {
        _ = verify(plugin)

        XCTAssertEqual(messenger.sent, [])

        listener.onPending()

        XCTAssertEqual(messenger.sent.count, 1)
        XCTAssertEqual(
            messenger.sent.first?.hasSuffix("VerifySpeedFlutterApi.onPending"),
            true
        )
    }

    func testANewDartRunEndsOnlyTheCallsOfItsOwnEngine() throws {
        let other = attachedPlugin(FakeMessenger())
        let replies = verify(plugin)

        try other.attach()
        listener.onSuccess(token: "token")

        XCTAssertEqual(try? replies().first?.get(), "token")

        let oldReplies = verify(plugin)

        try plugin.attach()
        listener.onSuccess(token: "token2")

        XCTAssertEqual(oldReplies().count, 0)
        XCTAssertEqual(try? check(plugin)().first?.get().token, "token2")
    }

    func testATokenForAClosedEngineIsKeptForTheNextOne() throws {
        let registrar = try XCTUnwrap(
            FlutterEngine(name: "test").registrar(forPlugin: "FlutterVerifyspeedPlugin")
        )
        let replies = verify(plugin)

        XCTAssertFalse(messenger.handlers.isEmpty)

        plugin.detachFromEngine(for: registrar)
        listener.onSuccess(token: "token")

        XCTAssertTrue(messenger.handlers.isEmpty)
        XCTAssertEqual(replies().count, 0)

        let next = attachedPlugin(FakeMessenger())

        XCTAssertEqual(
            try? check(next)().first?.get(),
            SessionMessage(state: .completed, token: "token", verificationKey: "key")
        )
    }

    /// Flutter tells only published plugins that their engine is closed.
    func testThePluginIsPublished() throws {
        let engine = FlutterEngine(name: "test")

        XCTAssertTrue(engine.run())
        defer { engine.destroyContext() }

        let registrar = try XCTUnwrap(engine.registrar(forPlugin: "FlutterVerifyspeedPlugin"))

        FlutterVerifyspeedPlugin.register(with: registrar)

        XCTAssertTrue(
            engine.valuePublished(byPlugin: "FlutterVerifyspeedPlugin") is FlutterVerifyspeedPlugin
        )
    }
}
