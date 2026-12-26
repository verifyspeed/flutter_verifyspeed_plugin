package co.verifyspeed.flutter_verifyspeed_plugin

import co.verifyspeed.android.InterruptedSession
import co.verifyspeed.android.VerifySpeedError
import co.verifyspeed.android.VerifySpeedErrorType
import co.verifyspeed.android.VerifySpeedListener

/**
 * Answers every call exactly once, and keeps a result that arrives when no call waits for it.
 *
 * There is one for the whole process, and it is used on the main thread only. An `owner` is the
 * Flutter engine that made a call.
 */
internal class VerificationCoordinator(
    private val sdk: SdkGateway,
    private val openStorePage: (deepLink: String) -> Unit,
    private val clock: () -> Long,
) {
    /** A message verification. Without [reply], nobody waits for its result. */
    private class Run(
        val key: String,
        val deepLink: String,
        var owner: Any?,
        var onPending: (() -> Unit)?,
        var reply: ((Result<String>) -> Unit)?,
    ) {
        fun takeReply(): ((Result<String>) -> Unit)? {
            val taken = reply

            owner = null
            onPending = null
            reply = null

            return taken
        }
    }

    private class Check(var owner: Any?, var reply: ((Result<SessionMessage>) -> Unit)?)

    private class Kept(val key: String, val result: Result<SessionMessage>, val time: Long)

    private var run: Run? = null
    private var kept: Kept? = null
    private val checks = mutableSetOf<Check>()

    fun start(
        owner: Any,
        deepLink: String,
        verificationKey: String,
        redirectToStore: Boolean,
        onPending: () -> Unit,
        reply: (Result<String>) -> Unit,
    ) {
        val old = run
        val new = Run(verificationKey.trim(), deepLink, owner, onPending, reply)

        run = new
        kept = null

        // The same key and link is a double tap, and must not stop the verification.
        if (old != null && (old.key != new.key || old.deepLink != new.deepLink)) {
            sdk.cancel(old.key)
        }

        sdk.startDeepLink(deepLink, verificationKey, listenerOf(new, redirectToStore))
        old?.takeReply()?.invoke(cancelled())
    }

    fun check(owner: Any, reply: (Result<SessionMessage>) -> Unit) {
        val result = takeKept()

        if (result != null) return reply(result)

        val check = Check(owner, reply)

        checks += check
        sdk.findInterruptedSession { found ->
            checks -= check
            answer(check, found)
        }
    }

    /** Null stands for any message verification. */
    fun cancel(verificationKey: String?) {
        val key = verificationKey?.trim()

        if (key?.isEmpty() == true) return

        sdk.cancel(key)

        if (key == null || kept?.key == key) kept = null

        val current = run

        if (current == null || (key != null && current.key != key)) return

        run = null
        current.takeReply()?.invoke(cancelled())
    }

    /** The screen of [owner] is gone: its call ends, but the verification can be continued. */
    fun interrupt(owner: Any) {
        if (run?.owner !== owner) return

        run?.takeReply()?.invoke(failure("Interrupted", "The screen was closed by the system"))
    }

    /** Nobody listens to the answers for [owner] anymore. */
    fun abandon(owner: Any) {
        if (run?.owner === owner) run?.takeReply()

        checks
            .filter { it.owner === owner }
            .forEach {
                it.owner = null
                it.reply = null
            }
    }

    private fun listenerOf(run: Run, redirectToStore: Boolean) =
        object : VerifySpeedListener {
            override fun onPending() {
                if (isCurrent()) run.onPending?.invoke()
            }

            override fun onSuccess(token: String) {
                if (!isCurrent()) return

                finish(Result.success(token), canBeContinued = false)
            }

            override fun onFail(error: VerifySpeedError) {
                if (!isCurrent()) return

                if (error.type == VerifySpeedErrorType.AppNotInstalled && redirectToStore) {
                    openStorePage(run.deepLink)
                }

                finish(Result.failure(error.toFlutterError()), error.canBeContinued)
            }

            private fun isCurrent() = this@VerificationCoordinator.run === run

            private fun finish(result: Result<String>, canBeContinued: Boolean) {
                val reply = run.takeReply()

                this@VerificationCoordinator.run = null

                if (reply != null) return reply(result)

                if (!canBeContinued) keep(run.key, result.map { completed(it, run.key) })
            }
        }

    private fun answer(check: Check, found: Result<InterruptedSession>) {
        val session = found.getOrNull()
        val reply = check.reply

        if (session is InterruptedSession.Completed) {
            val result = Result.success(completed(session.token, session.verificationKey))

            if (reply != null) return reply(result)

            // A result that is already kept is from a newer verification.
            if (kept == null) keep(session.verificationKey, result)

            return
        }

        if (reply == null) return

        reply(
            takeKept()
                ?: found.fold(
                    onSuccess = { Result.success(unfinished(it)) },
                    onFailure = { Result.failure(it.toFlutterError()) },
                ),
        )
    }

    private fun keep(key: String, result: Result<SessionMessage>) {
        kept = Kept(key, result, clock())
    }

    private fun takeKept(): Result<SessionMessage>? {
        val taken = kept

        kept = null

        return taken?.takeIf { clock() - it.time <= KEEP_MS }?.result
    }

    private fun completed(token: String, key: String) =
        SessionMessage(SessionState.COMPLETED, token, verificationKey = key)

    private fun unfinished(session: InterruptedSession) =
        if (session is InterruptedSession.Pending) {
            SessionMessage(
                SessionState.PENDING,
                deepLink = session.deepLink,
                methodName = session.methodName,
                verificationKey = session.verificationKey,
                expiresAtMillis = session.expiresAtMillis,
            )
        } else {
            SessionMessage(SessionState.NOT_FOUND)
        }

    private fun cancelled() = failure("Cancelled", "The verification was cancelled")

    private fun failure(type: String, message: String): Result<String> =
        Result.failure(FlutterError(type, message))

    private companion object {
        const val KEEP_MS = 5 * 60 * 1000L
    }
}

private val VerifySpeedError.canBeContinued
    get() =
        type == VerifySpeedErrorType.Network ||
            type == VerifySpeedErrorType.Server ||
            type == VerifySpeedErrorType.RateLimited

internal fun Throwable.toFlutterError(): FlutterError =
    when (this) {
        is FlutterError -> this
        is VerifySpeedError ->
            FlutterError(type.name, message, mapOf("code" to code, "httpStatus" to httpStatus))
        // Without the message, which can contain private data.
        else -> FlutterError("Unknown", javaClass.simpleName)
    }
