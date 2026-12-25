package co.verifyspeed.flutter_verifyspeed_plugin

import android.app.Activity
import android.os.SystemClock
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding

/** Connects one Flutter engine to the VerifySpeed SDK. */
class FlutterVerifyspeedPlugin
internal constructor(
    private val sdk: SdkGateway,
    private val coordinator: VerificationCoordinator,
) : FlutterPlugin, ActivityAware, VerifySpeedHostApi {
    /** Flutter creates the plugin with this one. */
    constructor() : this(sharedSdk, sharedCoordinator)

    private var activity: Activity? = null
    private var flutterApi: VerifySpeedFlutterApi? = null

    // Engine

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        flutterApi = VerifySpeedFlutterApi(binding.binaryMessenger)
        VerifySpeedHostApi.setUp(binding.binaryMessenger, this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        VerifySpeedHostApi.setUp(binding.binaryMessenger, null)
        flutterApi = null
        coordinator.abandon(this)
    }

    // Activity

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        sdk.setActivity(binding.activity)
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onDetachedFromActivity() {
        activity = null
        coordinator.interrupt(this)
    }

    // Calls from Dart

    override fun attach() = coordinator.abandon(this)

    override fun initialize(
        clientKey: String,
        callback: (Result<List<MethodMessage>>) -> Unit,
    ) =
        sdk.initialize(clientKey) { result ->
            callback(
                result
                    .map { methods -> methods.map { MethodMessage(it.methodName, it.displayName) } }
                    .withFlutterError(),
            )
        }

    override fun verifyWithDeepLink(
        callId: Long,
        deepLink: String,
        verificationKey: String,
        redirectToStore: Boolean,
        callback: (Result<String>) -> Unit,
    ) {
        val activity = activity

        if (activity == null) {
            val error = FlutterError("ActivityNotSet", "There is no screen to verify from")

            return callback(Result.failure(error))
        }

        // The SDK knows only one activity, and another engine can have set it.
        sdk.setActivity(activity)
        coordinator.start(
            owner = this,
            deepLink = deepLink,
            verificationKey = verificationKey,
            redirectToStore = redirectToStore,
            onPending = { flutterApi?.onPending(callId) {} },
            reply = callback,
        )
    }

    override fun validateOtp(
        otpCode: String,
        verificationKey: String,
        callback: (Result<String>) -> Unit,
    ) = sdk.validateOtp(otpCode, verificationKey) { callback(it.withFlutterError()) }

    override fun checkInterruptedSession(callback: (Result<SessionMessage>) -> Unit) =
        coordinator.check(this, callback)

    override fun cancel(verificationKey: String?) = coordinator.cancel(verificationKey)

    override fun setCrashReporting(enabled: Boolean) = sdk.setCrashReporting(enabled)

    override fun nativeSdkVersion() = sdk.version

    private fun <T> Result<T>.withFlutterError(): Result<T> =
        fold({ Result.success(it) }, { Result.failure(it.toFlutterError()) })

    /** Shared by all engines, because the SDK is too. */
    private companion object {
        val sharedSdk = RealSdkGateway()
        val sharedCoordinator =
            VerificationCoordinator(
                sharedSdk,
                openStorePage = sharedSdk::openStorePage,
                clock = SystemClock::elapsedRealtime,
            )
    }
}
