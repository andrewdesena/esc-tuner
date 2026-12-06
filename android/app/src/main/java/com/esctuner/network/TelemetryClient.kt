package com.esctuner.network

import kotlinx.coroutines.*
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import okhttp3.*
import okio.ByteString
import org.json.JSONObject
import kotlin.math.sin

/** Compatible JSON bridge contract, NOT the stock Linker protocol. Units: RPM, A, V, °C. */
data class TelemetrySample(
    val timestamp: Long = System.currentTimeMillis(), val rpm: Double?, val current: Double?,
    val voltage: Double?, val temperature: Double?, val erpm: Double? = null
) {
    companion object {
        fun parse(text: String): TelemetrySample? = runCatching {
            val obj = JSONObject(text)
            fun number(key: String): Double? = (obj.opt(key) as? Number)?.toDouble()?.takeIf { it.isFinite() }
            TelemetrySample(rpm = number("rpm"), current = number("current"), voltage = number("voltage"),
                temperature = number("temperature"), erpm = number("erpm"))
                .takeIf { listOf(it.rpm, it.current, it.voltage, it.temperature, it.erpm).any { n -> n != null } }
        }.getOrNull()
    }
}
enum class TelemetryType(val displayName: String) {
    RPM("RPM"), CURRENT("Current (A)"), VOLTAGE("Voltage (V)"), TEMPERATURE("Temperature (°C)");
    fun value(s: TelemetrySample): Double? = when (this) {
        RPM -> s.rpm; CURRENT -> s.current; VOLTAGE -> s.voltage; TEMPERATURE -> s.temperature
    }
}

class TelemetryHistory(private val capacity: Int = 300) {
    init { require(capacity > 0) }
    private val buffer = java.util.ArrayDeque<TelemetrySample>()
    fun append(sample: TelemetrySample) { if (buffer.size == capacity) buffer.removeFirst(); buffer.addLast(sample) }
    fun snapshot(): List<TelemetrySample> = buffer.toList()
    fun clear() = buffer.clear()
}
data class TelemetryState(val status: String = "Stopped", val running: Boolean = false,
    val live: Boolean = false, val samples: List<TelemetrySample> = emptyList())

/** Parent-owned scope, immutable snapshots, capped UI publication and bounded receive queue. */
class TelemetryWebSocketClient(private val scope: CoroutineScope,
    private val http: OkHttpClient = OkHttpClient.Builder().pingInterval(2, java.util.concurrent.TimeUnit.SECONDS).build()) {
    private val mutable = MutableStateFlow(TelemetryState())
    val state = mutable.asStateFlow()
    private var job: Job? = null
    private var socket: WebSocket? = null
    private var generation = 0

    fun startDemo() {
        stop()
        val token = generation
        job = scope.launch {
            val history = TelemetryHistory()
            var tick = 0.0
            while (isActive && token == generation) {
                val load = (sin(tick++ / 15) + 1) / 2
                history.append(TelemetrySample(rpm = load * 18000, current = load * 28,
                    voltage = 12.6 - load * 1.2, temperature = 30 + load * 15))
                mutable.value = TelemetryState("DEMO — simulated data", true, true, history.snapshot())
                delay(100)
            }
        }
    }

    fun startBridge(url: String) {
        stop()
        val request = runCatching { Request.Builder().url(url).build() }.getOrNull()
        if (!(url.startsWith("ws://") || url.startsWith("wss://")) || request == null) {
            mutable.value = TelemetryState("Invalid WebSocket URL"); return
        }
        val token = generation
        job = scope.launch {
            var backoff = 1000L
            while (isActive && token == generation) {
                mutable.value = mutable.value.copy(status = "Connecting to JSON bridge…", running = true, live = false)
                val incoming = Channel<String>(Channel.CONFLATED)
                val ws = http.newWebSocket(request, object : WebSocketListener() {
                    override fun onMessage(webSocket: WebSocket, text: String) { incoming.trySend(text) }
                    override fun onMessage(webSocket: WebSocket, bytes: ByteString) { incoming.trySend(bytes.utf8()) }
                    override fun onFailure(webSocket: WebSocket, t: Throwable, response: Response?) { incoming.close(t) }
                    override fun onClosed(webSocket: WebSocket, code: Int, reason: String) { incoming.close() }
                    override fun onClosing(webSocket: WebSocket, code: Int, reason: String) { webSocket.close(code, reason); incoming.close() }
                })
                socket = ws
                val history = TelemetryHistory()
                var lastPublish = 0L
                try {
                    while (isActive && token == generation) {
                        val sample = withTimeout(3000) {
                            var parsed: TelemetrySample? = null
                            while (parsed == null) parsed = TelemetrySample.parse(incoming.receive())
                            requireNotNull(parsed)
                        }
                        history.append(sample)
                        val now = System.nanoTime()
                        if (now - lastPublish >= 100_000_000) {
                            mutable.value = TelemetryState("LIVE — JSON bridge", true, true, history.snapshot())
                            lastPublish = now
                        }
                        backoff = 1000
                    }
                } catch (e: CancellationException) {
                    if (!currentCoroutineContext().isActive) throw e
                } catch (_: Exception) {
                    // Retry network/protocol failures; never write ESC parameters.
                } finally { ws.cancel(); incoming.cancel() }
                if (token != generation) return@launch
                mutable.value = mutable.value.copy(status = "Disconnected / stale — retrying in ${backoff / 1000}s", live = false)
                delay(backoff)
                backoff = (backoff * 2).coerceAtMost(16000)
            }
        }
    }

    fun stop() {
        generation++
        job?.cancel(); job = null
        socket?.cancel(); socket = null
        mutable.value = mutable.value.copy(status = "Stopped — previous values are stale", running = false, live = false)
    }
}
