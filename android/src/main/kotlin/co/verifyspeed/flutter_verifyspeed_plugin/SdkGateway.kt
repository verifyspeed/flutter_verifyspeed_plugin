package co.verifyspeed.flutter_verifyspeed_plugin

import android.app.Activity
import co.verifyspeed.android.InterruptedSession
import co.verifyspeed.android.MethodModel
import co.verifyspeed.android.VerifySpeed
import co.verifyspeed.android.VerifySpeedError
import co.verifyspeed.android.VerifySpeedListener
import java.lang.ref.WeakReference
import java.util.concurrent.CompletableFuture

/** The functions of the VerifySpeed SDK that the plugin uses. Tests replace it. */
internal interface SdkGateway {
    val version: String

    fun setActivity(activity: Activity)

    fun setCrashReporting(enabled: Boolean)

    fun initialize(clientKey: String, done: (Result<List<MethodModel>>) -> Unit)

    /** Every failure goes to [listener], also one that the SDK throws. */
    fun startDeepLink(deepLink: String, verificationKey: String, listener: VerifySpeedListener)

    fun validateOtp(otpCode: String, verificationKey: String, done: (Result<String>) -> Unit)

    fun findInterruptedSession(done: (Result<InterruptedSession>) -> Unit)

    /** Null stands for any message verification. */
    fun cancel(verificationKey: String?)
}

internal class RealSdkGateway : SdkGateway {
    private var activity = WeakReference<Activity>(null)

    override val version = VerifySpeed.VERSION

    override fun setActivity(activity: Activity) {
        this.activity = WeakReference(activity)
        VerifySpeed.setActivity(activity)
    }

    override fun setCrashReporting(enabled: Boolean) = VerifySpeed.setCrashReporting(enabled)

    override fun initialize(clientKey: String, done: (Result<List<MethodModel>>) -> Unit) {
        VerifySpeed.setClientKey(clientKey)
        VerifySpeed.initialize().whenDone(done)
    }

    override fun startDeepLink(
        deepLink: String,
        verificationKey: String,
        listener: VerifySpeedListener,
    ) {
        try {
            // Without the store, because then a missing messenger is reported at once.
            VerifySpeed.verifyPhoneNumberWithDeepLink(deepLink, verificationKey, false, listener)
        } catch (error: VerifySpeedError) {
            listener.onFail(error)
        }
    }

    override fun validateOtp(
        otpCode: String,
        verificationKey: String,
        done: (Result<String>) -> Unit,
    ) = VerifySpeed.validateOTP(otpCode, verificationKey, null).whenDone(done)

    override fun findInterruptedSession(done: (Result<InterruptedSession>) -> Unit) =
        VerifySpeed.findInterruptedSession().whenDone(done)

    override fun cancel(verificationKey: String?) =
        if (verificationKey == null) VerifySpeed.cancel() else VerifySpeed.cancel(verificationKey)

    fun openStorePage(deepLink: String) {
        activity.get()?.openStorePageFor(deepLink)
    }

    private fun <T> CompletableFuture<T>.whenDone(done: (Result<T>) -> Unit) {
        whenComplete { value, error ->
            done(if (error == null) Result.success(value) else Result.failure(error))
        }
    }
}
