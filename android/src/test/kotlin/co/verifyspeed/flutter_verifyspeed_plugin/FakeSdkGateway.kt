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

    val activities = mutableListOf<Activity>()
    val crashReporting = mutableListOf<Boolean>()
    val clientKeys = mutableListOf<String>()
    val otps = mutableListOf<Pair<String, String>>()
    val starts = mutableListOf<Start>()
    val cancelled = mutableListOf<String?>()
    val searches = mutableListOf<(Result<InterruptedSession>) -> Unit>()

    var methods = Result.success(emptyList<MethodModel>())
    var otpResult = Result.success("token")

    val listener
        get() = starts.last().listener

    override val version = "2.0.0"

    override fun setActivity(activity: Activity) {
        activities += activity
    }

    override fun setCrashReporting(enabled: Boolean) {
        crashReporting += enabled
    }

    override fun initialize(clientKey: String, done: (Result<List<MethodModel>>) -> Unit) {
        clientKeys += clientKey
        done(methods)
    }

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
    ) {
        otps += otpCode to verificationKey
        done(otpResult)
    }

    override fun findInterruptedSession(done: (Result<InterruptedSession>) -> Unit) {
        searches += done
    }

    override fun cancel(verificationKey: String?) {
        cancelled += verificationKey
    }
}
