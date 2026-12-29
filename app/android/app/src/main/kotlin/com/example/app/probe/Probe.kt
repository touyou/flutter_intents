package com.example.app.probe

import android.os.Handler
import android.os.Looper
import androidx.annotation.RequiresApi
import androidx.appfunctions.AppFunctionAppUnknownException
import androidx.appfunctions.AppFunctionCancelledException
import androidx.appfunctions.AppFunctionDeclaration
import androidx.appfunctions.AppFunctionDeniedException
import androidx.appfunctions.AppFunctionDisabledException
import androidx.appfunctions.AppFunctionElementAlreadyExistsException
import androidx.appfunctions.AppFunctionElementNotFoundException
import androidx.appfunctions.AppFunctionException
import androidx.appfunctions.AppFunctionInvalidArgumentException
import androidx.appfunctions.AppFunctionLimitExceededException
import androidx.appfunctions.AppFunctionNotSupportedException
import androidx.appfunctions.AppFunctionPermissionRequiredException
import androidx.appfunctions.AppFunctionSerializable
import androidx.appfunctions.AppFunctionService
import androidx.appfunctions.AppFunctionServiceEntryPoint
import io.flutter.plugin.common.MethodChannel
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.TimeoutCancellationException
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import org.json.JSONObject

/**
 * Trip
 */
@AppFunctionSerializable(isDescribedByKDoc = true)
data class Trip(
    /** DESC_first "q" */
    val first: Leg,
    /** DESC_second "q" */
    val second: Leg? = null,
    /** DESC_others "q" */
    val others: List<Leg>,
    /** DESC_more "q" */
    val more: List<Leg>? = null,
    /** DESC_cabins "q" (one of: a, b) */
    val cabins: List<String>,
    /** DESC_dates "q" */
    val dates: List<String>? = null,
    /** DESC_ages "q" */
    val ages: IntArray,
    /** DESC_flags "q" */
    val flags: BooleanArray? = null,
    /** DESC_n "q" */
    val n: Int? = null,
    /** DESC_cabin "q" (one of: a) */
    val cabin: String? = null,
)

private fun Trip.toDartValues(): Map<String, Any?> = mapOf(
    "first" to first.toDartValues(),
    "second" to second?.toDartValues(),
    "others" to others.map { it.toDartValues() },
    "more" to more?.map { it.toDartValues() },
    "cabins" to cabins,
    "dates" to dates,
    "ages" to ages.toList(),
    "flags" to flags?.toList(),
    "n" to n,
    "cabin" to cabin,
)

/**
 * Leg
 */
@AppFunctionSerializable(isDescribedByKDoc = true)
data class Leg(
    /** DESC_stop "q" */
    val stop: String,
    /** DESC_km "q" */
    val km: DoubleArray? = null,
)

private fun Leg.toDartValues(): Map<String, Any?> = mapOf(
    "stop" to stop,
    "km" to km?.toList(),
)

/**
 * Bridge between Android AppFunctions and Flutter MethodChannel.
 * Call [initialize] with the MethodChannel from AppIntentsPlugin
 * before any AppFunction methods are invoked.
 *
 * Calls are unbounded unless [initialize] is given a timeout. Either way the
 * bridge tells Dart when a call is abandoned (timeout or caller cancellation),
 * so a handler can stop early through `AppIntentExecution.current`.
 */
class AppFunctionsBridge private constructor(
    private val channel: MethodChannel,
    private val executionTimeoutMillis: Long?
) {

    companion object {
        private var instance: AppFunctionsBridge? = null

        /**
         * [executionTimeoutMillis] optionally bounds each call (null, the default,
         * means no bound). A handler that has not answered in time fails the call
         * and is told to stop, but stopping is cooperative: it may still finish
         * and commit its side effect, and the caller may retry. Make bounded
         * handlers idempotent. Must be positive when set. Intents declared
         * `longRunning` are never bounded.
         */
        fun initialize(
            channel: MethodChannel,
            executionTimeoutMillis: Long? = null
        ) {
            require(executionTimeoutMillis == null || executionTimeoutMillis > 0) {
                "executionTimeoutMillis must be positive, or null for no bound"
            }
            instance = AppFunctionsBridge(channel, executionTimeoutMillis)
        }

        fun getInstance(): AppFunctionsBridge =
            instance ?: throw IllegalStateException(
                "AppFunctionsBridge not initialized. Call initialize() first."
            )

        private val nativeHandlers =
            ConcurrentHashMap<String, suspend (Map<String, Any?>) -> String>()

        /**
         * Registers the Kotlin handler for an intent declared
         * `@IntentSpec(implementation: IntentImplementation.kotlin)`. It receives the
         * same params map a Dart handler would and returns the result as JSON.
         * Register from `Application.onCreate`: an AppFunction call can start the
         * process without an Activity. Throw an [AppFunctionException] subclass to
         * report a typed error.
         */
        fun registerNativeHandler(
            identifier: String,
            handler: suspend (Map<String, Any?>) -> String
        ) {
            nativeHandlers[identifier] = handler
        }

        suspend fun executeNative(identifier: String, params: Map<String, Any?>): String {
            val handler = nativeHandlers[identifier]
                ?: throw AppFunctionAppUnknownException(
                    "No Kotlin handler registered for $identifier. Call AppFunctionsBridge.registerNativeHandler()."
                )
            return handler(params)
        }
    }

    /**
     * Runs the Dart handler for [identifier]. Bounded only when [initialize]
     * was given a timeout and [longRunning] is not set; the generated code sets
     * it for intents declared `@IntentSpec(longRunning: true)`.
     */
    suspend fun executeIntent(
        identifier: String,
        params: Map<String, Any?>,
        longRunning: Boolean = false
    ): String = withContext(Dispatchers.Main) {
        val executionId = UUID.randomUUID().toString()
        val timeout = executionTimeoutMillis
        if (longRunning || timeout == null) {
            awaitDartReply(identifier, params, executionId)
        } else {
            try {
                withTimeout(timeout) {
                    awaitDartReply(identifier, params, executionId)
                }
            } catch (e: TimeoutCancellationException) {
                // Not left as a CancellationException: the AppFunctions dispatcher
                // would report that as a cancellation by the caller, not a failure.
                throw RuntimeException(
                    "Intent $identifier timed out after ${timeout}ms", e
                )
            }
        }
    }

    /**
     * One MethodChannel round trip. Opens a Dart execution scope under
     * [executionId] so the handler is told when the call is abandoned.
     */
    private suspend fun awaitDartReply(
        identifier: String,
        params: Map<String, Any?>,
        executionId: String
    ): String = suspendCancellableCoroutine { cont ->
        cont.invokeOnCancellation { cause ->
            notifyCancellation(executionId, cause)
        }
        channel.invokeMethod(
            "executeIntent",
            mapOf(
                "identifier" to identifier,
                "params" to params + ("_executionId" to executionId)
            ),
            object : MethodChannel.Result {
                override fun success(result: Any?) {
                    cont.resume(encodeReply(result))
                }

                override fun error(code: String, message: String?, details: Any?) {
                    cont.resumeWithException(toAppFunctionException(code, message))
                }

                override fun notImplemented() {
                    cont.resumeWithException(AppFunctionAppUnknownException("executeIntent is not implemented on the Dart side"))
                }
            }
        )
    }

    /**
     * Encodes the Dart handler reply as JSON. A map or list from Dart arrives
     * as a Kotlin Map / List, whose toString() is not JSON (`{a=1}`).
     */
    private fun encodeReply(result: Any?): String = when (result) {
        null -> "{}"
        is String -> result
        else -> JSONObject.wrap(result)?.toString() ?: result.toString()
    }

    /**
     * Tells Dart the execution was abandoned so the handler can stop early.
     * Cancellation handlers may run on any thread; the MethodChannel must be
     * driven from the main one. A late reply from Dart is ignored by the
     * already-cancelled continuation.
     */
    private fun notifyCancellation(executionId: String, cause: Throwable?) {
        val reason = if (cause is TimeoutCancellationException) "timeout" else "cancelled"
        Handler(Looper.getMainLooper()).post {
            channel.invokeMethod(
                "intentCancelled",
                mapOf("executionId" to executionId, "reason" to reason)
            )
        }
    }

    /**
     * Maps a Dart `AppIntentError` code to the matching AppFunctions exception,
     * so the caller receives a typed error category instead of a generic failure.
     * Unknown codes become [AppFunctionAppUnknownException] with the code kept in the message.
     */
    private fun toAppFunctionException(
        code: String,
        message: String?
    ): AppFunctionException = when (code) {
        "invalidParameters" -> AppFunctionInvalidArgumentException(message)
        "notFound" -> AppFunctionElementNotFoundException(message)
        "alreadyExists" -> AppFunctionElementAlreadyExistsException(message)
        "denied" -> AppFunctionDeniedException(message)
        "permissionRequired" -> AppFunctionPermissionRequiredException(message)
        "notSupported" -> AppFunctionNotSupportedException(message)
        "disabled" -> AppFunctionDisabledException(message)
        "limitExceeded" -> AppFunctionLimitExceededException(message)
        "handlerNotFound" -> AppFunctionAppUnknownException(message)
        "userCancelled" -> AppFunctionCancelledException(message)
        else -> AppFunctionAppUnknownException("$code: $message")
    }
}


/**
 * Generated AppFunctions from Flutter Intents annotations.
 * DO NOT MODIFY BY HAND.
 *
 * AppFunctions exist on Android 16 (API 36) and later only; the host app
 * keeps its own minSdk. The AndroidManifest.xml entry for [ProbeAppFunctionService]
 * must set `android:enabled="@bool/app_intents_app_functions_service_enabled"`.
 * The attribute is required: without it the exported service stays enabled
 * below API 36, where another app could bind it and crash this app
 * on class load.
 */
@RequiresApi(36)
@AppFunctionServiceEntryPoint(
    serviceName = "ProbeAppFunctionService",
    appFunctionXmlFileName = "probe_app_functions",
)
abstract class GeneratedAppFunctions : AppFunctionService() {
    private val bridge: AppFunctionsBridge
        get() = AppFunctionsBridge.getInstance()

    /**
     * Plan
     *
     * @param trip Trip
     * @param back Back (optional)
     */
    @AppFunctionDeclaration(isDescribedByKDoc = true)
    suspend fun planTrip(
        trip: Trip,
        back: Trip? = null
    ): String {
        val params = mutableMapOf<String, Any?>()
        params["trip"] = trip.toDartValues()
        if (back != null) params["back"] = back.toDartValues()
        return bridge.executeIntent("com.example.planTrip", params)
    }
}
