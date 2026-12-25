package co.verifyspeed.flutter_verifyspeed_plugin

import android.app.Activity
import co.verifyspeed.android.InterruptedSession
import co.verifyspeed.android.MethodModel
import co.verifyspeed.android.VerifySpeedListener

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
