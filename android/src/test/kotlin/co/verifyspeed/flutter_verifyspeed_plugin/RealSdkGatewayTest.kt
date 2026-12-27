package co.verifyspeed.flutter_verifyspeed_plugin

import co.verifyspeed.android.InterruptedSession
import co.verifyspeed.android.MethodModel
import co.verifyspeed.android.VerifySpeed
import co.verifyspeed.android.VerifySpeedError
import co.verifyspeed.android.VerifySpeedErrorType
import co.verifyspeed.android.VerifySpeedListener
import java.util.concurrent.CompletableFuture
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertSame
import org.mockito.Mockito.mock
import org.mockito.Mockito.mockStatic
import org.mockito.Mockito.never
import org.mockito.Mockito.verify

internal class RealSdkGatewayTest {
    private val verifySpeed = mockStatic(VerifySpeed::class.java)
    private val gateway = RealSdkGateway()
    private val error = VerifySpeedError("text", VerifySpeedErrorType.Network)

    @AfterTest fun close() = verifySpeed.close()

    @Test
    fun `initialize sets the client key first`() {
        val methods = listOf(MethodModel("sms-otp", "SMS"))
        val calls = mutableListOf<String>()
        val results = mutableListOf<Result<List<MethodModel>>>()

        verifySpeed
            .`when`<Unit> { VerifySpeed.setClientKey("client") }
            .thenAnswer { calls.add("setClientKey") }
        verifySpeed
            .`when`<CompletableFuture<List<MethodModel>>> { VerifySpeed.initialize() }
            .thenAnswer {
                calls.add("initialize")
                CompletableFuture.completedFuture(methods)
            }

        gateway.initialize("client") { results += it }

        assertEquals(listOf("setClientKey", "initialize"), calls)
        assertSame(methods, results.single().getOrThrow())
    }

    @Test
    fun `the SDK never opens the store by itself`() {
        val listener = mock(VerifySpeedListener::class.java)

        gateway.startDeepLink("link", "key", listener)

        verifySpeed.verify {
            VerifySpeed.verifyPhoneNumberWithDeepLink("link", "key", false, listener)
        }
    }

    @Test
    fun `an error that is thrown at the start goes to the listener`() {
        val listener = mock(VerifySpeedListener::class.java)

        verifySpeed
            .`when`<Unit> {
                VerifySpeed.verifyPhoneNumberWithDeepLink("link", "key", false, listener)
            }
            .thenAnswer { throw error }

        gateway.startDeepLink("link", "key", listener)

        verify(listener).onFail(error)
    }

    @Test
    fun `a wrong code is reported once`() {
        val results = mutableListOf<Result<String>>()

        verifySpeed
            .`when`<CompletableFuture<String>> { VerifySpeed.validateOTP("123", "key", null) }
            .thenReturn(CompletableFuture<String>().apply { completeExceptionally(error) })

        gateway.validateOtp("123", "key") { results += it }

        assertSame(error, results.single().exceptionOrNull())
    }

    @Test
    fun `the interrupted session is passed on when it is known`() {
        val future = CompletableFuture<InterruptedSession>()
        val results = mutableListOf<Result<InterruptedSession>>()

        verifySpeed
            .`when`<CompletableFuture<InterruptedSession>> { VerifySpeed.findInterruptedSession() }
            .thenReturn(future)

        gateway.findInterruptedSession { results += it }

        assertEquals(0, results.size)

        future.complete(InterruptedSession.NotFound)

        assertSame(InterruptedSession.NotFound, results.single().getOrThrow())
    }

    @Test
    fun `cancel without a key stops any verification`() {
        gateway.cancel(null)

        verifySpeed.verify { VerifySpeed.cancel() }
    }

    @Test
    fun `cancel with a key stops only that verification`() {
        gateway.cancel("key")

        verifySpeed.verify { VerifySpeed.cancel("key") }
        verifySpeed.verify({ VerifySpeed.cancel() }, never())
    }

    @Test
    fun `crash reports are turned off in the SDK`() {
        gateway.setCrashReporting(false)

        verifySpeed.verify { VerifySpeed.setCrashReporting(false) }
    }
}
