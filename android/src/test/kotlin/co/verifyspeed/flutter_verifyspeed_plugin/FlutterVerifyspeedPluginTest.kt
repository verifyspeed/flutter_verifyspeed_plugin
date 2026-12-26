package co.verifyspeed.flutter_verifyspeed_plugin

import android.app.Activity
import co.verifyspeed.android.InterruptedSession
import co.verifyspeed.android.MethodModel
import co.verifyspeed.android.VerifySpeedError
import co.verifyspeed.android.VerifySpeedErrorType
import io.flutter.embedding.engine.plugins.FlutterPlugin.FlutterPluginBinding
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.BinaryMessenger
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertTrue
import org.mockito.Mockito.mock
import org.mockito.Mockito.mockingDetails
import org.mockito.Mockito.`when`

internal class FlutterVerifyspeedPluginTest {
    /** A plugin with its own engine and activity. */
    private inner class Screen {
        val messenger: BinaryMessenger = mock(BinaryMessenger::class.java)
        val activity: Activity = mock(Activity::class.java)
        val plugin = FlutterVerifyspeedPlugin(sdk, coordinator)

        private val engineBinding = mock(FlutterPluginBinding::class.java)

        init {
            `when`(engineBinding.binaryMessenger).thenReturn(messenger)
            plugin.onAttachedToEngine(engineBinding)
        }

        fun attachActivity() = plugin.onAttachedToActivity(bindingOf(activity))

        fun detachEngine() = plugin.onDetachedFromEngine(engineBinding)

        fun verify(key: String = "key"): MutableList<Result<String>> {
            val replies = mutableListOf<Result<String>>()

            plugin.verifyWithDeepLink(7, "whatsapp://send", key, true) { replies += it }

            return replies
        }

        fun check(): MutableList<Result<SessionMessage>> {
            val replies = mutableListOf<Result<SessionMessage>>()

            plugin.checkInterruptedSession { replies += it }

            return replies
        }

        /** The channels on which Dart was called. */
        fun sentChannels() =
            mockingDetails(messenger)
                .invocations
                .filter { it.method.name == "send" }
                .map { it.arguments.first() as String }

        /** True if the engine can call the plugin. */
        fun isListening(): Boolean {
            val handlers = mutableMapOf<Any?, Any?>()

            mockingDetails(messenger)
                .invocations
                .filter { it.method.name == "setMessageHandler" }
                .forEach { handlers[it.arguments[0]] = it.arguments[1] }

            return handlers.isNotEmpty() && handlers.values.all { it != null }
        }
    }

    private val sdk = FakeSdkGateway()
    private val coordinator = VerificationCoordinator(sdk, openStorePage = {}, clock = { 0 })
    private val screen = Screen()

    private fun bindingOf(activity: Activity): ActivityPluginBinding =
        mock(ActivityPluginBinding::class.java).also {
            `when`(it.activity).thenReturn(activity)
        }

    private fun Result<*>.errorCode() = assertIs<FlutterError>(exceptionOrNull()).code

    // Activity

    @Test
    fun `attach and reattach give the activity to the SDK`() {
        val recreated = mock(Activity::class.java)

        screen.attachActivity()
        screen.plugin.onDetachedFromActivityForConfigChanges()
        screen.plugin.onReattachedToActivityForConfigChanges(bindingOf(recreated))

        assertEquals(listOf(screen.activity, recreated), sdk.activities)
    }

    @Test
    fun `a rotation does not end the call`() {
        screen.attachActivity()
        val replies = screen.verify()

        screen.plugin.onDetachedFromActivityForConfigChanges()
        screen.plugin.onReattachedToActivityForConfigChanges(bindingOf(screen.activity))

        assertTrue(replies.isEmpty())

        sdk.listener.onSuccess("token")

        assertEquals("token", replies.single().getOrThrow())
    }

    @Test
    fun `a closed screen ends the call with Interrupted`() {
        screen.attachActivity()
        val replies = screen.verify()

        screen.plugin.onDetachedFromActivity()

        assertEquals("Interrupted", replies.single().errorCode())
        assertTrue(sdk.cancelled.isEmpty())
    }

    @Test
    fun `without an activity, a verification fails and the SDK is not called`() {
        assertEquals("ActivityNotSet", screen.verify().single().errorCode())

        screen.attachActivity()
        screen.plugin.onDetachedFromActivity()

        assertEquals("ActivityNotSet", screen.verify().single().errorCode())
        assertTrue(sdk.starts.isEmpty())
    }

    @Test
    fun `a verification uses the activity of its own engine`() {
        val other = Screen()

        screen.attachActivity()
        other.attachActivity()
        screen.verify()

        assertEquals(screen.activity, sdk.activities.last())
    }

    @Test
    fun `the calls that need no activity work without one`() {
        val methods = mutableListOf<Result<List<MethodMessage>>>()
        val tokens = mutableListOf<Result<String>>()

        sdk.methods = Result.success(listOf(MethodModel("sms-otp", "SMS")))
        screen.plugin.initialize("client") { methods += it }
        screen.plugin.validateOtp("123", "key") { tokens += it }
        screen.plugin.cancel(null)
        screen.plugin.setCrashReporting(false)

        assertEquals(listOf(MethodMessage("sms-otp", "SMS")), methods.single().getOrThrow())
        assertEquals("token", tokens.single().getOrThrow())
        assertEquals(listOf("client"), sdk.clientKeys)
        assertEquals(listOf("123" to "key"), sdk.otps)
        assertEquals(listOf<String?>(null), sdk.cancelled)
        assertEquals(listOf(false), sdk.crashReporting)
        assertEquals("2.0.0", screen.plugin.nativeSdkVersion())
    }

    // Errors

    @Test
    fun `errors of the SDK keep their type, code and status`() {
        val error = VerifySpeedError("text", VerifySpeedErrorType.InvalidOtp, "E1", 400)
        val replies = mutableListOf<Result<*>>()

        sdk.methods = Result.failure(error)
        sdk.otpResult = Result.failure(error)
        screen.plugin.initialize("client") { replies += it }
        screen.plugin.validateOtp("123", "key") { replies += it }

        assertEquals(2, replies.size)
        replies.forEach {
            val reply = assertIs<FlutterError>(it.exceptionOrNull())

            assertEquals("InvalidOtp", reply.code)
            assertEquals("text", reply.message)
            assertEquals(mapOf("code" to "E1", "httpStatus" to 400), reply.details)
        }
    }

    // Engine

    @Test
    fun `the plugin listens while it is attached to an engine`() {
        assertTrue(screen.isListening())

        screen.detachEngine()

        assertEquals(false, screen.isListening())
    }

    @Test
    fun `a token for a closed engine is kept for the next one`() {
        screen.attachActivity()
        val replies = screen.verify()

        screen.detachEngine()
        sdk.listener.onSuccess("token")

        assertTrue(replies.isEmpty())
        assertEquals(
            SessionMessage(SessionState.COMPLETED, "token", verificationKey = "key"),
            Screen().check().single().getOrThrow(),
        )
    }

    @Test
    fun `a new Dart run ends only the calls of its own engine`() {
        screen.attachActivity()
        val replies = screen.verify()

        Screen().plugin.attach()
        sdk.listener.onSuccess("token")

        assertEquals("token", replies.single().getOrThrow())

        val oldReplies = screen.verify()

        screen.plugin.attach()
        sdk.listener.onSuccess("token2")

        assertTrue(oldReplies.isEmpty())
        assertEquals("token2", screen.check().single().getOrThrow().token)
    }

    @Test
    fun `an interrupted session is passed on`() {
        val replies = screen.check()

        sdk.searches.single()(Result.success(InterruptedSession.Pending(null, "key", null, 1000)))

        assertEquals(
            SessionMessage(SessionState.PENDING, verificationKey = "key", expiresAtMillis = 1000),
            replies.single().getOrThrow(),
        )
    }

    @Test
    fun `Dart is told that the message has not arrived yet`() {
        screen.attachActivity()
        screen.verify()

        assertTrue(screen.sentChannels().isEmpty())

        sdk.listener.onPending()

        assertTrue(screen.sentChannels().single().endsWith("VerifySpeedFlutterApi.onPending"))
    }
}
