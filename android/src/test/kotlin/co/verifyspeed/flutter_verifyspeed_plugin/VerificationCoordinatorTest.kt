package co.verifyspeed.flutter_verifyspeed_plugin

import co.verifyspeed.android.InterruptedSession
import co.verifyspeed.android.VerifySpeedError
import co.verifyspeed.android.VerifySpeedErrorType
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertNull

internal class VerificationCoordinatorTest {
    private class Call {
        val replies = mutableListOf<Result<String>>()
        var pendingCount = 0

        val token
            get() = replies.single().getOrThrow()

        val error
            get() = assertIs<FlutterError>(replies.single().exceptionOrNull())
    }

    private val sdk = FakeSdkGateway()
    private val openedStores = mutableListOf<String>()
    private var now = 1_000L
    private val coordinator =
        VerificationCoordinator(sdk, openStorePage = { openedStores += it }, clock = { now })

    private val engine = Any()
    private val otherEngine = Any()

    private fun start(
        key: String = "key",
        link: String = "whatsapp://send?text=$key",
        owner: Any = engine,
        redirectToStore: Boolean = true,
        onReply: () -> Unit = {},
    ): Call {
        val call = Call()

        coordinator.start(
            owner = owner,
            deepLink = link,
            verificationKey = key,
            redirectToStore = redirectToStore,
            onPending = { call.pendingCount++ },
            reply = {
                call.replies += it
                onReply()
            },
        )

        return call
    }

    private fun check(owner: Any = engine): MutableList<Result<SessionMessage>> {
        val replies = mutableListOf<Result<SessionMessage>>()

        coordinator.check(owner) { replies += it }

        return replies
    }

    private fun error(type: VerifySpeedErrorType, code: String? = null, status: Int? = null) =
        VerifySpeedError("text", type, code, status)

    private fun completed(token: String = "token", key: String = "key") =
        SessionMessage(SessionState.COMPLETED, token, verificationKey = key)

    private val notFound = SessionMessage(SessionState.NOT_FOUND)

    // Results

    @Test
    fun `a token is replied once, also if the SDK reports twice`() {
        val call = start()
        val listener = sdk.listener

        listener.onSuccess("token")
        listener.onSuccess("token")
        listener.onFail(error(VerifySpeedErrorType.Network))

        assertEquals("token", call.token)
    }

    @Test
    fun `the link and key reach the SDK`() {
        start(key = "key", link = "tg://resolve")

        assertEquals("tg://resolve", sdk.starts.single().deepLink)
        assertEquals("key", sdk.starts.single().verificationKey)
    }

    @Test
    fun `pending is forwarded each time, and the token still arrives`() {
        val call = start()

        sdk.listener.onPending()
        sdk.listener.onPending()
        sdk.listener.onSuccess("token")
        sdk.listener.onPending()

        assertEquals(2, call.pendingCount)
        assertEquals("token", call.token)
    }

    @Test
    fun `a failure keeps its type, message, code and status`() {
        val call = start()

        sdk.listener.onFail(error(VerifySpeedErrorType.RateLimited, "A1", 429))

        assertEquals("RateLimited", call.error.code)
        assertEquals("text", call.error.message)
        assertEquals(mapOf("code" to "A1", "httpStatus" to 429), call.error.details)
    }

    @Test
    fun `an unexpected exception shows its class but not its message`() {
        val error = IllegalStateException("key=secret").toFlutterError()

        assertEquals("Unknown", error.code)
        assertEquals("IllegalStateException", error.message)
    }

    // One verification at a time

    @Test
    fun `a new verification ends the old one, also of another engine`() {
        val old = start(key = "old", owner = otherEngine)
        val new = start(key = "new")

        assertEquals("Cancelled", old.error.code)
        assertEquals(listOf<String?>("old"), sdk.cancelled)

        sdk.listener.onSuccess("token")

        assertEquals("token", new.token)
    }

    @Test
    fun `a double tap ends the first call but does not cancel in the SDK`() {
        val first = start()
        val second = start()

        assertEquals("Cancelled", first.error.code)
        assertEquals(emptyList(), sdk.cancelled)

        sdk.listener.onSuccess("token")

        assertEquals("token", second.token)
    }

    @Test
    fun `the same key with another link is cancelled in the SDK`() {
        start(link = "whatsapp://a")
        start(link = "whatsapp://b")

        assertEquals(listOf<String?>("key"), sdk.cancelled)
    }

    @Test
    fun `a bad link while another verification runs leaves nothing open`() {
        val old = start(key = "old")
        val new = start(key = "new", link = "bad")

        sdk.listener.onFail(error(VerifySpeedErrorType.InvalidDeepLink))

        assertEquals("Cancelled", old.error.code)
        assertEquals("InvalidDeepLink", new.error.code)
    }

    @Test
    fun `a late result of a replaced verification is ignored`() {
        val old = start(key = "old")
        val oldListener = sdk.listener
        val new = start(key = "new")

        oldListener.onPending()
        oldListener.onSuccess("old token")

        assertEquals("Cancelled", old.error.code)
        assertEquals(0, old.pendingCount)
        assertEquals(0, new.replies.size)

        val replies = check()

        assertEquals(1, sdk.searches.size)
        assertEquals(0, replies.size)
    }

    @Test
    fun `a reply that starts a new verification does not disturb it`() {
        var next: Call? = null

        start(key = "first", onReply = { next = start(key = "second") })
        sdk.listener.onFail(error(VerifySpeedErrorType.VerificationFailed))
        sdk.listener.onSuccess("token")

        assertEquals("token", next?.token)
    }

    // Cancel

    @Test
    fun `cancel without a key or with the same key ends the call`() {
        listOf(null, "key", " key ").forEach { key ->
            val call = start()

            coordinator.cancel(key)

            assertEquals("Cancelled", call.error.code)
            assertEquals(key?.trim(), sdk.cancelled.last())
        }
    }

    @Test
    fun `cancel with another key or an empty one does not end the call`() {
        val call = start()

        coordinator.cancel("other")
        coordinator.cancel(" ")

        assertEquals(0, call.replies.size)

        sdk.listener.onSuccess("token")

        assertEquals("token", call.token)
    }

    @Test
    fun `a key that is not running is still cancelled in the SDK`() {
        coordinator.cancel("key")

        assertEquals(listOf<String?>("key"), sdk.cancelled)
    }

    // Results that nobody waits for

    @Test
    fun `interrupt ends the call and keeps a later token`() {
        val call = start()

        coordinator.interrupt(engine)
        sdk.listener.onPending()
        sdk.listener.onSuccess("token")

        assertEquals("Interrupted", call.error.code)
        assertEquals(0, call.pendingCount)
        assertEquals(completed(), check().single().getOrThrow())
        assertEquals(emptyList(), sdk.cancelled)
    }

    @Test
    fun `abandon does not reply and keeps a later token for one check`() {
        val call = start()

        coordinator.abandon(engine)
        sdk.listener.onSuccess("token")

        assertEquals(0, call.replies.size)
        assertEquals(completed(), check(otherEngine).single().getOrThrow())

        check()

        assertEquals(1, sdk.searches.size)
    }

    @Test
    fun `a final failure is kept too`() {
        start()
        coordinator.abandon(engine)
        sdk.listener.onFail(error(VerifySpeedErrorType.VerificationTimedOut, "A1", 400))

        val error = assertIs<FlutterError>(check().single().exceptionOrNull())

        assertEquals("VerificationTimedOut", error.code)
        assertEquals(mapOf("code" to "A1", "httpStatus" to 400), error.details)
    }

    @Test
    fun `a failure that can be continued is not kept`() {
        listOf(
                VerifySpeedErrorType.Network,
                VerifySpeedErrorType.Server,
                VerifySpeedErrorType.RateLimited,
            )
            .forEach { type ->
                start()
                coordinator.abandon(engine)
                sdk.listener.onFail(error(type))
                sdk.searches.clear()

                check()

                assertEquals(1, sdk.searches.size, type.name)
            }
    }

    @Test
    fun `interrupt and abandon do not touch the verification of another engine`() {
        val call = start()

        coordinator.interrupt(otherEngine)
        coordinator.abandon(otherEngine)
        sdk.listener.onSuccess("token")

        assertEquals("token", call.token)
    }

    @Test
    fun `an interrupted call is not answered again`() {
        val call = start()

        coordinator.interrupt(engine)
        coordinator.interrupt(engine)
        coordinator.cancel(null)

        assertEquals("Interrupted", call.error.code)
    }

    private fun keepToken() {
        start()
        coordinator.abandon(engine)
        sdk.listener.onSuccess("token")
    }

    @Test
    fun `a kept result is there for 5 minutes`() {
        keepToken()
        now += 5 * 60 * 1000

        assertEquals(completed(), check().single().getOrThrow())

        keepToken()
        now += 5 * 60 * 1000 + 1

        assertEquals(0, check().size)
    }

    @Test
    fun `a kept result is dropped by a new start and by a matching cancel`() {
        keepToken()
        start(key = "new")

        assertEquals(0, check().size)

        listOf(null, "key").forEach { key ->
            keepToken()
            coordinator.cancel(key)

            assertEquals(0, check().size)
        }
    }

    @Test
    fun `a kept result survives the cancel of another key`() {
        keepToken()
        coordinator.cancel("other")

        assertEquals(completed(), check().single().getOrThrow())
    }

    // Check

    @Test
    fun `check gives what the SDK found`() {
        val answers =
            mapOf(
                InterruptedSession.Completed("token", "key") to completed(),
                InterruptedSession.Pending("link", "key", "method", 1000) to
                    SessionMessage(
                        SessionState.PENDING,
                        deepLink = "link",
                        methodName = "method",
                        verificationKey = "key",
                        expiresAtMillis = 1000,
                    ),
                InterruptedSession.Pending(null, "key", null, 1000) to
                    SessionMessage(
                        SessionState.PENDING,
                        verificationKey = "key",
                        expiresAtMillis = 1000,
                    ),
                InterruptedSession.NotFound to notFound,
            )

        answers.forEach { (answer, message) ->
            val replies = check()

            sdk.searches.last()(Result.success(answer))

            assertEquals(message, replies.single().getOrThrow())
        }
    }

    @Test
    fun `check gives the failure of the SDK`() {
        val replies = check()

        sdk.searches.single()(Result.failure(error(VerifySpeedErrorType.Network)))

        assertEquals("Network", assertIs<FlutterError>(replies.single().exceptionOrNull()).code)
    }

    @Test
    fun `a result that is kept during a check answers it`() {
        start()
        coordinator.abandon(engine)
        val replies = check()

        sdk.listener.onSuccess("token")
        sdk.searches.single()(Result.success(InterruptedSession.NotFound))

        assertEquals(completed(), replies.single().getOrThrow())
    }

    @Test
    fun `a token from the SDK is given first, and a kept one stays for the next check`() {
        val replies = check(otherEngine)

        keepToken()
        sdk.searches.single()(Result.success(InterruptedSession.Completed("old token", "old")))

        assertEquals(completed("old token", "old"), replies.single().getOrThrow())
        assertEquals(completed(), check().single().getOrThrow())
    }

    @Test
    fun `an older token that nobody waits for does not replace a kept one`() {
        check()
        keepToken()
        sdk.searches.single()(Result.success(InterruptedSession.Completed("old token", "old")))

        assertEquals(completed(), check().single().getOrThrow())
    }

    @Test
    fun `a token for a check that nobody waits for is kept`() {
        val replies = check()

        coordinator.abandon(engine)
        sdk.searches.single()(Result.success(InterruptedSession.Completed("token", "key")))

        assertEquals(0, replies.size)
        assertEquals(completed(), check(otherEngine).single().getOrThrow())
    }

    @Test
    fun `a final failure for a check that nobody waits for is kept`() {
        check()
        coordinator.abandon(engine)
        sdk.searches.single()(
            Result.failure(error(VerifySpeedErrorType.VerificationFailed, "A1", 400))
        )

        val error = assertIs<FlutterError>(check(otherEngine).single().exceptionOrNull())

        assertEquals("VerificationFailed", error.code)
        assertEquals(mapOf("code" to "A1", "httpStatus" to 400), error.details)
    }

    @Test
    fun `a check that failed without ending the verification is not kept`() {
        listOf(
                VerifySpeedErrorType.Network,
                VerifySpeedErrorType.ActivityNotSet,
                VerifySpeedErrorType.Unknown,
            )
            .forEach { type ->
                sdk.searches.clear()
                check()
                coordinator.abandon(engine)
                sdk.searches.single()(Result.failure(error(type)))

                assertEquals(0, check(otherEngine).size, type.name)
            }
    }

    @Test
    fun `a failure that is kept without its key is dropped by any cancel`() {
        check()
        coordinator.abandon(engine)
        sdk.searches.single()(Result.failure(error(VerifySpeedErrorType.VerificationFailed)))

        coordinator.cancel("key")

        assertEquals(0, check(otherEngine).size)
    }

    @Test
    fun `an answer from before a new start is not kept`() {
        check()
        start("new", owner = otherEngine)
        coordinator.abandon(engine)
        sdk.searches.single()(Result.success(InterruptedSession.Completed("old token", "old")))

        assertEquals(0, check(otherEngine).size)
        assertEquals(2, sdk.searches.size)
    }

    // Store page

    @Test
    fun `a missing messenger opens its store page once if the app wants that`() {
        val call = start(link = "tg://resolve")

        sdk.listener.onFail(error(VerifySpeedErrorType.AppNotInstalled))

        assertEquals(listOf("tg://resolve"), openedStores)
        assertEquals("AppNotInstalled", call.error.code)
    }

    @Test
    fun `a missing messenger opens nothing if the app does not want that`() {
        val call = start(redirectToStore = false)

        sdk.listener.onFail(error(VerifySpeedErrorType.AppNotInstalled))

        assertEquals(emptyList(), openedStores)
        assertEquals("AppNotInstalled", call.error.code)
    }

    @Test
    fun `other failures and replaced verifications do not open the store`() {
        start(key = "old")
        val oldListener = sdk.listener
        start(key = "new")

        oldListener.onFail(error(VerifySpeedErrorType.AppNotInstalled))
        sdk.listener.onFail(error(VerifySpeedErrorType.InvalidDeepLink))

        assertEquals(emptyList(), openedStores)
        assertNull(sdk.cancelled.firstOrNull { it == "new" })
    }
}
