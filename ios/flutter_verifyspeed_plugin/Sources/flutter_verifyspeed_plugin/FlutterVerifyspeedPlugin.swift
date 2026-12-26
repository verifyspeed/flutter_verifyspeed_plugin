import Flutter

/// Connects one Flutter engine to the VerifySpeed SDK.
public final class FlutterVerifyspeedPlugin: NSObject, FlutterPlugin, VerifySpeedHostApi {
    /// Shared by all engines, because the SDK is too.
    private static let sharedSdk = RealSdkGateway()
    private static let sharedCoordinator = VerificationCoordinator(
        sdk: sharedSdk,
        clock: { Date().timeIntervalSince1970 }
    )

    private let messenger: FlutterBinaryMessenger
    private let flutterApi: VerifySpeedFlutterApi
    private let sdk: SdkGateway
    private let coordinator: VerificationCoordinator

    init(
        messenger: FlutterBinaryMessenger,
        sdk: SdkGateway,
        coordinator: VerificationCoordinator
    ) {
        self.messenger = messenger
        self.flutterApi = VerifySpeedFlutterApi(binaryMessenger: messenger)
        self.sdk = sdk
        self.coordinator = coordinator
    }

    // MARK: - Engine

    public static func register(with registrar: FlutterPluginRegistrar) {
        let plugin = FlutterVerifyspeedPlugin(
            messenger: registrar.messenger(),
            sdk: sharedSdk,
            coordinator: sharedCoordinator
        )

        plugin.listen()
        // Flutter calls detachFromEngine only for published plugins.
        registrar.publish(plugin)
    }

    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        VerifySpeedHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
        coordinator.abandon(owner: self)
    }

    func listen() {
        VerifySpeedHostApiSetup.setUp(binaryMessenger: messenger, api: self)
    }

    // MARK: - Calls from Dart

    func attach() throws {
        coordinator.abandon(owner: self)
    }

    func initialize(
        clientKey: String,
        completion: @escaping (Result<[MethodMessage], Error>) -> Void
    ) {
        sdk.initialize(clientKey: clientKey) { result in
            completion(
                result
                    .map { methods in
                        methods.map {
                            MethodMessage(methodName: $0.methodName, displayName: $0.displayName)
                        }
                    }
                    .mapError { $0.pigeonError }
            )
        }
    }

    func verifyWithDeepLink(
        callId: Int64,
        deepLink: String,
        verificationKey: String,
        redirectToStore: Bool,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        coordinator.start(
            owner: self,
            deepLink: deepLink,
            verificationKey: verificationKey,
            redirectToStore: redirectToStore,
            onPending: { [flutterApi] in flutterApi.onPending(callId: callId) { _ in } },
            reply: completion
        )
    }

    func validateOtp(
        otpCode: String,
        verificationKey: String,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        sdk.validateOtp(otpCode, verificationKey: verificationKey) {
            completion($0.mapError { $0.pigeonError })
        }
    }

    func checkInterruptedSession(completion: @escaping (Result<SessionMessage, Error>) -> Void) {
        coordinator.check(owner: self, reply: completion)
    }

    func cancel(verificationKey: String?) throws {
        coordinator.cancel(verificationKey: verificationKey)
    }

    func setCrashReporting(enabled: Bool) throws {
        sdk.setCrashReporting(enabled)
    }

    func nativeSdkVersion() throws -> String {
        sdk.version
    }
}
