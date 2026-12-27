import VerifySpeed_IOS

/// The functions of the VerifySpeed SDK that the plugin uses. Tests replace it.
protocol SdkGateway: AnyObject {
    var version: String { get }

    func setCrashReporting(_ enabled: Bool)

    func initialize(
        clientKey: String,
        done: @escaping (Result<[MethodModel], Error>) -> Void
    )

    func startDeepLink(
        _ deepLink: String,
        verificationKey: String,
        redirectToStore: Bool,
        listener: VerifySpeedListener
    )

    func validateOtp(
        _ otpCode: String,
        verificationKey: String,
        done: @escaping (Result<String, Error>) -> Void
    )

    func checkInterruptedSession(done: @escaping (Result<InterruptedSession, Error>) -> Void)

    /// Nil stands for any message verification.
    func cancel(verificationKey: String?)
}

final class RealSdkGateway: SdkGateway {
    private final class OtpListener: VerifySpeedListener {
        private let done: (Result<String, Error>) -> Void

        init(done: @escaping (Result<String, Error>) -> Void) {
            self.done = done
        }

        func onSuccess(token: String) {
            done(.success(token))
        }

        func onFail(error: VerifySpeedError) {
            done(.failure(error))
        }
    }

    var version: String { VerifySpeed.version }

    func setCrashReporting(_ enabled: Bool) {
        VerifySpeed.setCrashReporting(enabled)
    }

    func initialize(
        clientKey: String,
        done: @escaping (Result<[MethodModel], Error>) -> Void
    ) {
        VerifySpeed.shared.setClientKey(clientKey)
        VerifySpeed.shared.initialize { done($0.mapError { $0 }) }
    }

    func startDeepLink(
        _ deepLink: String,
        verificationKey: String,
        redirectToStore: Bool,
        listener: VerifySpeedListener
    ) {
        VerifySpeed.shared.verifyPhoneNumberWithDeepLink(
            deeplink: deepLink,
            verificationKey: verificationKey,
            redirectToStore: redirectToStore,
            callBackListener: listener
        )
    }

    func validateOtp(
        _ otpCode: String,
        verificationKey: String,
        done: @escaping (Result<String, Error>) -> Void
    ) {
        VerifySpeed.shared.validateOTP(
            otpCode: otpCode,
            verificationKey: verificationKey,
            callBackListener: OtpListener(done: done)
        )
    }

    func checkInterruptedSession(
        done: @escaping (Result<InterruptedSession, Error>) -> Void
    ) {
        VerifySpeed.shared.checkInterruptedSession { done($0.mapError { $0 }) }
    }

    func cancel(verificationKey: String?) {
        if let verificationKey {
            VerifySpeed.shared.cancel(verificationKey: verificationKey)
        } else {
            VerifySpeed.shared.cancel()
        }
    }
}
