import Flutter
import VerifySpeed_IOS

public class FlutterVerifyspeedPlugin: NSObject, FlutterPlugin, VerifySpeedHostApi {
    public static func register(with registrar: FlutterPluginRegistrar) {
        VerifySpeedHostApiSetup.setUp(
            binaryMessenger: registrar.messenger(),
            api: FlutterVerifyspeedPlugin()
        )
    }

    func attach() throws {}

    func initialize(
        clientKey: String,
        completion: @escaping (Result<[MethodMessage], Error>) -> Void
    ) {
        completion(.failure(notAvailable))
    }

    func verifyWithDeepLink(
        callId: Int64,
        deepLink: String,
        verificationKey: String,
        redirectToStore: Bool,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        completion(.failure(notAvailable))
    }

    func validateOtp(
        otpCode: String,
        verificationKey: String,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        completion(.failure(notAvailable))
    }

    func checkInterruptedSession(completion: @escaping (Result<SessionMessage, Error>) -> Void) {
        completion(.failure(notAvailable))
    }

    func cancel(verificationKey: String?) throws {
        throw notAvailable
    }

    func setCrashReporting(enabled: Bool) throws {
        throw notAvailable
    }

    func nativeSdkVersion() throws -> String {
        VerifySpeed.version
    }

    private var notAvailable: PigeonError {
        PigeonError(code: "Unknown", message: "Not available on iOS yet", details: nil)
    }
}
