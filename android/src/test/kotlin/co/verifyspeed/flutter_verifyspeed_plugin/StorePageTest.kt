package co.verifyspeed.flutter_verifyspeed_plugin

import android.content.ActivityNotFoundException
import co.verifyspeed.android.VerifySpeedMethodDeepLinkType
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

internal class StorePageTest {
    private val opened = mutableListOf<String>()

    @Test
    fun `the links of each messenger are known`() {
        val telegram = VerifySpeedMethodDeepLinkType.Telegram
        val whatsApp = VerifySpeedMethodDeepLinkType.WhatsApp
        val viber = VerifySpeedMethodDeepLinkType.Viber

        assertEquals(telegram, storeTypeOf("tg", "resolve"))
        assertEquals(whatsApp, storeTypeOf("whatsapp", "send"))
        assertEquals(whatsApp, storeTypeOf("https", "wa.me"))
        assertEquals(viber, storeTypeOf("viber", null))
    }

    @Test
    fun `other links have no store page`() {
        assertNull(storeTypeOf("https", "example.com"))
        assertNull(storeTypeOf("https", null))
        assertNull(storeTypeOf(null, null))
    }

    @Test
    fun `the store app is opened, and not the website too`() {
        openStorePage(VerifySpeedMethodDeepLinkType.Viber) { opened += it }

        assertEquals(listOf("market://details?id=com.viber.voip"), opened)
    }

    @Test
    fun `without a store app, its website is opened`() {
        openStorePage(VerifySpeedMethodDeepLinkType.Viber) {
            if (it.startsWith("market:")) throw ActivityNotFoundException()

            opened += it
        }

        assertEquals(
            listOf("https://play.google.com/store/apps/details?id=com.viber.voip"),
            opened,
        )
    }

    @Test
    fun `a store page that can not be opened does not throw`() {
        openStorePage(VerifySpeedMethodDeepLinkType.Viber) { throw SecurityException() }
    }
}
