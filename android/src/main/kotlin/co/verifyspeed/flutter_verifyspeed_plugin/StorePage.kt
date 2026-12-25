package co.verifyspeed.flutter_verifyspeed_plugin

import android.app.Activity
import android.content.Intent
import android.net.Uri
import co.verifyspeed.android.VerifySpeedMethodDeepLinkType

/** Opens the store page of the messenger that [deepLink] needs. */
internal fun Activity.openStorePageFor(deepLink: String) {
    val link = Uri.parse(deepLink)
    val type = storeTypeOf(link.scheme, link.host) ?: return

    openStorePage(type) { startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(it))) }
}

internal fun storeTypeOf(scheme: String?, host: String?): VerifySpeedMethodDeepLinkType? =
    when {
        scheme == "tg" -> VerifySpeedMethodDeepLinkType.Telegram
        scheme == "viber" -> VerifySpeedMethodDeepLinkType.Viber
        scheme == "whatsapp" || (scheme == "https" && host == "wa.me") ->
            VerifySpeedMethodDeepLinkType.WhatsApp
        else -> null
    }

/** Never throws, because the error of the verification must still reach the app. */
internal fun openStorePage(type: VerifySpeedMethodDeepLinkType, open: (link: String) -> Unit) {
    val links =
        listOf(type.storeUI, "https://play.google.com/store/apps/details?id=${type.packageName}")

    links.firstOrNull { link -> runCatching { open(link) }.isSuccess }
}
