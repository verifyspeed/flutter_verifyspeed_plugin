package co.verifyspeed.flutter_verifyspeed_plugin

import android.app.Activity
import co.verifyspeed.android.InterruptedSession
import co.verifyspeed.android.MethodModel
import co.verifyspeed.android.VerifySpeedListener

internal class FakeSdkGateway : SdkGateway {
    class Start(
        val deepLink: String,
        val verificationKey: String,
        val listener: VerifySpeedListener,
    )

    val starts = mutableListOf<Start>()
    val cancelled = mutableListOf<String?>()
    val searches = mutableListOf<(Result<InterruptedSession>) -> Unit>()

    val listener
        get() = starts.last().listener

    override val version = "2.0.0"

    override fun setActivity(activity: Activity) = Unit

    override fun setCrashReporting(enabled: Boolean) = Unit

    override fun initialize(clientKey: String, done: (Result<List<MethodModel>>) -> Unit) = Unit

    override fun startDeepLink(
        deepLink: String,
        verificationKey: String,
        listener: VerifySpeedListener,
    ) {
        starts += Start(deepLink, verificationKey, listener)
    }

    override fun validateOtp(
        otpCode: String,
        verificationKey: String,
        done: (Result<String>) -> Unit,
    ) = Unit

    override fun findInterruptedSession(done: (Result<InterruptedSession>) -> Unit) {
        searches += done
    }

    override fun cancel(verificationKey: String?) {
        cancelled += verificationKey
    }
}
