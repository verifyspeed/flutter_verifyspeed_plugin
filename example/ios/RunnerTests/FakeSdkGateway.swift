import VerifySpeed_IOS

@testable import flutter_verifyspeed_plugin

final class FakeSdkGateway: SdkGateway {
    struct Start {
        let deepLink: String
        let verificationKey: String
        let redirectToStore: Bool
        let listener: VerifySpeedListener
    }

    var methods: Result<[MethodModel], Error> = .success([])
    var otpResult: Result<String, Error> = .success("token")

    private(set) var crashReporting: [Bool] = []
    private(set) var clientKeys: [String] = []
    private(set) var otps: [[String]] = []
    private(set) var starts: [Start] = []
    private(set) var cancelled: [String?] = []
    var searches: [(Result<InterruptedSession, Error>) -> Void] = []

    let version = "2.0.0"

    func setCrashReporting(_ enabled: Bool) {
        crashReporting.append(enabled)
    }

    func initialize(
        clientKey: String,
        done: @escaping (Result<[MethodModel], Error>) -> Void
    ) {
        clientKeys.append(clientKey)
        done(methods)
    }

    func startDeepLink(
        _ deepLink: String,
        verificationKey: String,
        redirectToStore: Bool,
        listener: VerifySpeedListener
    ) {
        starts.append(
            Start(
                deepLink: deepLink,
                verificationKey: verificationKey,
                redirectToStore: redirectToStore,
                listener: listener
            )
        )
    }

    func validateOtp(
        _ otpCode: String,
        verificationKey: String,
        done: @escaping (Result<String, Error>) -> Void
    ) {
        otps.append([otpCode, verificationKey])
        done(otpResult)
    }

    func checkInterruptedSession(
        done: @escaping (Result<InterruptedSession, Error>) -> Void
    ) {
        searches.append(done)
    }

    func cancel(verificationKey: String?) {
        cancelled.append(verificationKey)
    }
}
