import Foundation
import VerifySpeed_IOS

/// Answers every call exactly once, and keeps a result that arrives when no call waits for it.
///
/// There is one for the whole process, and it is used on the main thread only. An `owner` is the
/// plugin of the Flutter engine that made a call.
final class VerificationCoordinator {
    typealias TokenReply = (Result<String, Error>) -> Void
    typealias SessionReply = (Result<SessionMessage, Error>) -> Void

    /// A message verification. Without an `owner`, nobody waits for its result.
    private final class Run {
        let key: String
        let deepLink: String

        private weak var owner: AnyObject?
        private let pendingCallback: () -> Void
        private let reply: TokenReply

        init(
            key: String,
            deepLink: String,
            owner: AnyObject,
            onPending: @escaping () -> Void,
            reply: @escaping TokenReply
        ) {
            self.key = key
            self.deepLink = deepLink
            self.owner = owner
            self.pendingCallback = onPending
            self.reply = reply
        }

        var onPending: (() -> Void)? { owner == nil ? nil : pendingCallback }

        func isOwned(by other: AnyObject) -> Bool { owner === other }

        func takeReply() -> TokenReply? {
            let taken = owner == nil ? nil : reply

            owner = nil

            return taken
        }
    }

    private final class Check {
        private weak var owner: AnyObject?
        private let answer: SessionReply

        /// A new verification has started since.
        var isOutdated = false

        init(owner: AnyObject, reply: @escaping SessionReply) {
            self.owner = owner
            self.answer = reply
        }

        var reply: SessionReply? { owner == nil ? nil : answer }

        func abandon(by other: AnyObject) {
            if owner === other { owner = nil }
        }
    }

    private struct Kept {
        /// Nil if a check failed, because the SDK does not say for which verification.
        let key: String?
        let result: Result<SessionMessage, Error>
        let time: TimeInterval
    }

    private final class Listener: VerifySpeedListener {
        private let run: Run
        private weak var coordinator: VerificationCoordinator?

        init(run: Run, coordinator: VerificationCoordinator) {
            self.run = run
            self.coordinator = coordinator
        }

        func onPending() {
            run.onPending?()
        }

        func onSuccess(token: String) {
            coordinator?.finish(run, .success(token), canBeContinued: false)
        }

        func onFail(error: VerifySpeedError) {
            coordinator?.finish(
                run,
                .failure(error.pigeonError),
                canBeContinued: error.canBeContinued
            )
        }
    }

    private static let keepTime: TimeInterval = 5 * 60

    private let sdk: SdkGateway
    private let clock: () -> TimeInterval

    private var run: Run?
    private var kept: Kept?
    private var checks: [Check] = []

    init(sdk: SdkGateway, clock: @escaping () -> TimeInterval) {
        self.sdk = sdk
        self.clock = clock
    }

    func start(
        owner: AnyObject,
        deepLink: String,
        verificationKey: String,
        redirectToStore: Bool,
        onPending: @escaping () -> Void,
        reply: @escaping TokenReply
    ) {
        let old = run
        let new = Run(
            key: verificationKey.trimmed,
            deepLink: deepLink,
            owner: owner,
            onPending: onPending,
            reply: reply
        )

        run = new
        kept = nil
        checks.forEach { $0.isOutdated = true }

        // The same key and link is a double tap, and must not stop the verification.
        if let old, old.key != new.key || old.deepLink != new.deepLink {
            sdk.cancel(verificationKey: old.key)
        }

        sdk.startDeepLink(
            deepLink,
            verificationKey: verificationKey,
            redirectToStore: redirectToStore,
            listener: Listener(run: new, coordinator: self)
        )
        old?.takeReply()?(.failure(cancelled))
    }

    func check(owner: AnyObject, reply: @escaping SessionReply) {
        if let result = takeKept() { return reply(result) }

        let check = Check(owner: owner, reply: reply)

        checks.append(check)
        sdk.checkInterruptedSession { [weak self] found in
            guard let self else { return }

            self.checks.removeAll { $0 === check }
            self.answer(check, found)
        }
    }

    /// Nil stands for any message verification.
    func cancel(verificationKey: String?) {
        let key = verificationKey?.trimmed

        if let key, key.isEmpty { return }

        sdk.cancel(verificationKey: key)

        if key == nil || kept?.key == nil || kept?.key == key { kept = nil }

        guard let current = run, key == nil || current.key == key else { return }

        run = nil
        current.takeReply()?(.failure(cancelled))
    }

    /// Nobody listens to the answers for `owner` anymore.
    func abandon(owner: AnyObject) {
        if let run, run.isOwned(by: owner) { _ = run.takeReply() }

        checks.forEach { $0.abandon(by: owner) }
    }

    private func finish(_ run: Run, _ result: Result<String, Error>, canBeContinued: Bool) {
        guard self.run === run else { return }

        let reply = run.takeReply()

        self.run = nil

        if let reply { return reply(result) }

        if !canBeContinued { keep(run.key, result.map { completed($0, run.key) }) }
    }

    private func answer(_ check: Check, _ found: Result<InterruptedSession, Error>) {
        let result: Result<SessionMessage, Error> =
            found.map(message(of:)).mapError { $0.pigeonError }
        var key: String?
        var isFinal = false

        switch found {
        case .success(.completed(_, let verificationKey)):
            key = verificationKey
            isFinal = true
        case .success:
            break
        case .failure(let error):
            isFinal = (error as? VerifySpeedError)?.endsVerification ?? false
        }

        if let reply = check.reply {
            return reply(key != nil ? result : takeKept() ?? result)
        }

        // A result that is already kept is from a newer verification.
        if isFinal, !check.isOutdated, kept == nil { keep(key, result) }
    }

    private func keep(_ key: String?, _ result: Result<SessionMessage, Error>) {
        kept = Kept(key: key, result: result, time: clock())
    }

    private func takeKept() -> Result<SessionMessage, Error>? {
        guard let taken = kept else { return nil }

        kept = nil

        return clock() - taken.time <= Self.keepTime ? taken.result : nil
    }

    private func completed(_ token: String, _ key: String) -> SessionMessage {
        SessionMessage(state: .completed, token: token, verificationKey: key)
    }

    private func message(of session: InterruptedSession) -> SessionMessage {
        switch session {
        case .completed(let token, let verificationKey):
            return completed(token, verificationKey)
        case .pending(let deepLink, let verificationKey, let methodName, let expiresAt):
            return SessionMessage(
                state: .pending,
                deepLink: deepLink,
                methodName: methodName,
                verificationKey: verificationKey,
                expiresAtMillis: Int64(expiresAt.timeIntervalSince1970 * 1000)
            )
        default:
            return SessionMessage(state: .notFound)
        }
    }

    private var cancelled: PigeonError {
        PigeonError(code: "Cancelled", message: "The verification was cancelled", details: nil)
    }
}

extension Error {
    /// The same error for Dart.
    var pigeonError: PigeonError {
        if let error = self as? PigeonError { return error }

        guard let error = self as? VerifySpeedError else {
            // Without its content, which can be private data.
            return PigeonError(code: "Unknown", message: "\(type(of: self))", details: nil)
        }

        let details: [String: (any Sendable)?] = [
            "code": error.code,
            "httpStatus": error.httpStatus,
        ]

        return PigeonError(code: error.type.name, message: error.message, details: details)
    }
}

extension VerifySpeedError {
    fileprivate var canBeContinued: Bool {
        type == .network || type == .server || type == .rateLimited
    }

    /// If a check failed with this, the verification has failed. Otherwise only the check did.
    fileprivate var endsVerification: Bool {
        type == .verificationFailed || type == .verificationTimedOut
            || type == .verificationNotActive
    }
}

extension String {
    fileprivate var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
