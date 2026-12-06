package com.esctuner.network

import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import okhttp3.*
import org.json.JSONObject
import java.util.concurrent.TimeUnit

// MARK: - Domain Models

/**
 * Represents a single ESC parameter
 */
data class Parameter(
    val id: String,
    val name: String,
    var value: String,
    val description: String? = null,
    val category: ParameterCategory = ParameterCategory.ADVANCED,
    val bounds: ParameterBounds? = null,
    val enumValues: List<String> = emptyList()
) {
    enum class ParameterCategory {
        BASIC,
        THROTTLE,
        PROTECTION,
        TIMING,
        TELEMETRY,
        ADVANCED
    }
}

data class ParameterBounds(
    val min: String,
    val max: String
)

/**
 * Represents a saved tune profile
 */
data class Profile(
    val id: String = java.util.UUID.randomUUID().toString(),
    val name: String,
    val description: String = "",
    val motorSpec: MotorSpec = MotorSpec(),
    val vehicleId: String? = null,
    val parameters: MutableMap<String, String> = mutableMapOf(),
    val createdAt: Long = System.currentTimeMillis(),
    val updatedAt: Long = System.currentTimeMillis()
) {
    data class MotorSpec(
        val kv: Int = 2050,
        val poleCount: Int = 14
    )
}

/**
 * ESC connection state
 */
sealed class ConnectionState {
    object Disconnected : ConnectionState()
    object Connecting : ConnectionState()
    object Connected : ConnectionState()
    data class Error(val message: String) : ConnectionState()
}

/**
 * Firmware information from the ESC
 */
data class FirmwareInfo(
    val version: String,
    val target: String,
    val bootloader: String? = null
)

// MARK: - WiFi Linker Client Interface

/**
 * Abstract interface for WiFi Linker HTTP client
 */
interface WiFiLinkerClient {
    /**
     * Connect to the WiFi Linker
     */
    suspend fun connect()
    
    /**
     * Disconnect from the WiFi Linker
     */
    fun disconnect()
    
    /**
     * Get all parameters
     */
    suspend fun getAllParameters(): List<Parameter>
    
    /**
     * Get a specific parameter
     */
    suspend fun getParameter(name: String): Parameter
    
    /**
     * Set a parameter value
     */
    suspend fun setParameter(name: String, value: String)
    
    /**
     * Save current configuration to ESC flash
     */
    suspend fun saveConfiguration()
    
    /**
     * Reset configuration to defaults
     */
    suspend fun resetConfiguration()
    
    /**
     * Get firmware info
     */
    suspend fun getFirmwareInfo(): FirmwareInfo
    
    /**
     * Connection state flow
     */
    val connectionState: StateFlow<ConnectionState>
}

// MARK: - WebSocket Implementation

/**
 * Real WiFi Linker client using WebSocket
 */
class WiFiLinkerWebSocketClient(
    private val url: String = "ws://192.168.4.1/ws"
) : WiFiLinkerClient {
    
    private val client = OkHttpClient.Builder()
        .readTimeout(0, TimeUnit.MILLISECONDS) // No timeout for WebSocket
        .pingInterval(30, TimeUnit.SECONDS)
        .build()
    
    private var webSocket: WebSocket? = null
    
    private val _connectionState = MutableStateFlow<ConnectionState>(ConnectionState.Disconnected)
    override val connectionState: StateFlow<ConnectionState> = _connectionState.asStateFlow()
    
    private val pendingRequests = mutableMapOf<String, (Result<String>) -> Unit>()
    private val requestQueue = java.util.concurrent.ConcurrentLinkedQueue<String>()
    
    override suspend fun connect() {
        _connectionState.value = ConnectionState.Connecting
        
        val request = Request.Builder().url(url).build()
        
        webSocket = client.newWebSocket(request, object : WebSocketListener() {
            override fun onOpen(webSocket: WebSocket, response: Response) {
                _connectionState.value = ConnectionState.Connected
            }
            
            override fun onMessage(webSocket: WebSocket, text: String) {
                handleMessage(text)
            }
            
            override fun onMessage(webSocket: WebSocket, bytes: okhttp3.internal.ByteString) {
                handleMessage(bytes.utf8())
            }
            
            override fun onFailure(webSocket: WebSocket, t: Throwable, response: Response?) {
                _connectionState.value = ConnectionState.Error(t.message ?: "Unknown error")
            }
            
            override fun onClosing(webSocket: WebSocket, code: Int, reason: String) {
                _connectionState.value = ConnectionState.Disconnected
            }
        })
    }
    
    override fun disconnect() {
        webSocket?.close(1000, "Client disconnect")
        webSocket = null
        _connectionState.value = ConnectionState.Disconnected
        
        // Clear pending requests
        pendingRequests.forEach { (_, completion) ->
            completion(Result.failure(Exception("Disconnected")))
        }
        pendingRequests.clear()
    }
    
    override suspend fun getAllParameters(): List<Parameter> {
        val response = sendCommand("show")
        
        // Parse response: multiple lines of "param_name: value" followed by "show\nOK\n"
        val lines = response.split("\n").filter { it.isNotBlank() }
        
        return lines.mapNotNull { line ->
            if (line == "show" || line == "OK" || line == "ERROR") {
                return@mapNotNull null
            }
            
            val parts = line.split(": ", limit = 2)
            if (parts.size < 2) return@mapNotNull null
            
            Parameter(
                id = parts[0],
                name = parts[0],
                value = parts[1],
                description = ParameterMetadata.getDescription(parts[0]),
                category = categorizeParameter(parts[0]),
                bounds = ParameterMetadata.getBounds(parts[0]),
                enumValues = ParameterMetadata.getEnumValues(parts[0])
            )
        }
    }
    
    override suspend fun getParameter(name: String): Parameter {
        val response = sendCommand("get $name")
        
        // Response: "get param_name: value\nOK\n"
        val lines = response.split("\n").filter { it.isNotBlank() }
        val dataLine = lines.find { it.startsWith("get $name:") }
            ?: throw Exception("Invalid response for parameter: $name")
        
        val parts = dataLine.split(": ", limit = 2)
        if (parts.size < 2) {
            throw Exception("Could not parse parameter value")
        }
        
        return Parameter(
            id = name,
            name = parts[0],
            value = parts[1],
            description = ParameterMetadata.getDescription(name),
            category = categorizeParameter(name),
            bounds = ParameterMetadata.getBounds(name),
            enumValues = ParameterMetadata.getEnumValues(name)
        )
    }
    
    override suspend fun setParameter(name: String, value: String) {
        sendCommand("set $name $value")
    }
    
    override suspend fun saveConfiguration() {
        sendCommand("save")
    }
    
    override suspend fun resetConfiguration() {
        sendCommand("reset")
    }
    
    override suspend fun getFirmwareInfo(): FirmwareInfo {
        val response = sendCommand("info")
        
        val lines = response.split("\n").filter { it.isNotBlank() }
        
        var version = "Unknown"
        var target = "Unknown"
        var bootloader: String? = null
        
        for (line in lines) {
            when {
                line.contains("ESCape", ignoreCase = true) || line.contains("v", ignoreCase = true) -> {
                    version = line
                }
                line.startsWith("Target:") -> {
                    target = line.removePrefix("Target: ").trim()
                }
            }
        }
        
        return FirmwareInfo(version, target, bootloader)
    }
    
    // MARK: - Private Methods
    
    private suspend fun sendCommand(command: String): String {
        return kotlinx.coroutines.suspendCancellableCoroutine { continuation ->
            val requestId = java.util.UUID.randomUUID().toString()
            
            pendingRequests[requestId] = { result ->
                continuation.resumeWith(result)
            }
            
            val message = "$command\n"
            webSocket?.send(message)
        }
    }
    
    private fun handleMessage(message: String) {
        // Simple heuristic: complete the first pending request
        synchronized(pendingRequests) {
            val iterator = pendingRequests.entries.iterator()
            if (iterator.hasNext()) {
                val entry = iterator.next()
                iterator.remove()
                entry.value(Result.success(message))
            }
        }
    }
    
    private fun categorizeParameter(name: String): Parameter.ParameterCategory {
        return when (name) {
            "arm", "throt_set" -> Parameter.ParameterCategory.BASIC
            "throt_mode", "throt_rev", "throt_ztc", "throt_cal" -> Parameter.ParameterCategory.THROTTLE
            "prot_sens", "prot_stall" -> Parameter.ParameterCategory.PROTECTION
            "timing", "sine_range", "sine_power", "freq_min" -> Parameter.ParameterCategory.TIMING
            "telem_mode" -> Parameter.ParameterCategory.TELEMETRY
            else -> Parameter.ParameterCategory.ADVANCED
        }
    }
}

// MARK: - Parameter Metadata Helper

/**
 * Shared helper for parameter descriptions, bounds, and enum values
 */
object ParameterMetadata {
    fun getDescription(name: String): String? {
        return when (name) {
            "arm" -> "Arms or disarms the ESC. When armed, the ESC will respond to throttle input."
            "throt_set" -> "Sets the throttle endpoint value. Controls maximum throttle output."
            "damp" -> "Enables damping mode to smooth out motor operation and reduce oscillation."
            "revdir" -> "Reverses the motor direction. Useful for reverse-oriented vehicles."
            "brushed" -> "Enables brushed motor mode instead of brushless."
            "throt_mode" -> "Selects throttle response curve mode (0-7). Different modes provide different acceleration characteristics."
            "throt_rev" -> "Controls throttle reverse percentage (100%, 75%, 50%, 25%)."
            "throt_ztc" -> "Zero throttle cutoff. Prevents motor from spinning at zero throttle."
            "throt_cal" -> "Throttle calibration mode. Use to calibrate throttle endpoints."
            "input_mode" -> "Selects input source: RX, iBUS, SBUS, CRSF, EXBUS, or HoTT."
            "telem_mode" -> "Selects telemetry protocol: KISS, KISS auto, iBUS, S.Port, CRSF, MSB, or HoTT."
            "prot_sens" -> "Sets protection sensitivity. Higher values trigger protection sooner."
            "bec" -> "Sets BEC voltage output: 5.5V, 6.5V, 7.4V, 8.4V, or 12V."
            "timing" -> "Motor timing advance. Higher values increase top-end power but may reduce efficiency."
            "sine_range" -> "Sine wave commutation range. Affects smoothness of motor operation."
            "sine_power" -> "Sine wave power level. Controls strength of sine wave commutation."
            "freq_min" -> "Minimum commutation frequency. Lower values allow slower motor speeds."
            "duty_spup" -> "Duty cycle for startup. Controls initial power delivery when spinning up."
            "duty_ramp" -> "Duty cycle ramp rate. Controls how quickly power increases during acceleration."
            "music" -> "RTTTL music string for audio feedback."
            "volume" -> "Volume level for audio feedback (0-100)."
            else -> null
        }
    }
    
    fun getBounds(name: String): ParameterBounds? {
        return when (name) {
            "throt_set" -> ParameterBounds("0", "100")
            "timing" -> ParameterBounds("0", "127")
            "sine_range" -> ParameterBounds("0", "127")
            "sine_power" -> ParameterBounds("0", "127")
            "freq_min" -> ParameterBounds("1000", "32000")
            "duty_spup" -> ParameterBounds("0", "100")
            "duty_ramp" -> ParameterBounds("0", "100")
            "volume" -> ParameterBounds("0", "100")
            else -> null
        }
    }
    
    fun getEnumValues(name: String): List<String> {
        return when (name) {
            "arm", "damp", "revdir", "brushed", "throt_ztc", "throt_cal" -> listOf("0", "1")
            "throt_mode" -> listOf("0", "1", "2", "3", "4", "5", "6", "7")
            "throt_rev" -> listOf("0", "1", "2", "3") // 100%, 75%, 50%, 25%
            "input_mode" -> listOf("0", "1", "2", "3", "4", "5", "6", "7") // RX, iBUS, SBUS, CRSF, EXBUS, HoTT
            "telem_mode" -> listOf("0", "1", "2", "3", "4", "5", "6") // KISS, KISS auto, iBUS, S.Port, CRSF, MSB, HoTT
            "bec" -> listOf("0", "1", "2", "3", "4") // 5.5V, 6.5V, 7.4V, 8.4V, 12V
            "duty_lock" -> listOf("0", "1", "2", "3")
            else -> emptyList()
        }
    }
}

// MARK: - Mock Client for Testing

/**
 * Mock client for testing without hardware
 */
class MockWiFiLinkerClient : WiFiLinkerClient {
    
    private val _connectionState = MutableStateFlow<ConnectionState>(ConnectionState.Disconnected)
    override val connectionState: StateFlow<ConnectionState> = _connectionState.asStateFlow()
    
    private val mockParameters = mutableMapOf(
        "arm" to "0",
        "throt_set" to "0",
        "damp" to "0",
        "revdir" to "0",
        "brushed" to "0",
        "throt_mode" to "0",
        "input_mode" to "0",
        "telem_mode" to "0",
        "bec" to "0"
    )
    
    override suspend fun connect() {
        _connectionState.value = ConnectionState.Connecting
        kotlinx.coroutines.delay(500) // 0.5 seconds
        _connectionState.value = ConnectionState.Connected
    }
    
    override fun disconnect() {
        _connectionState.value = ConnectionState.Disconnected
    }
    
    override suspend fun getAllParameters(): List<Parameter> {
        return mockParameters.map { (name, value) ->
            Parameter(
                id = name,
                name = name,
                value = value,
                description = ParameterMetadata.getDescription(name),
                category = Parameter.ParameterCategory.ADVANCED,
                bounds = ParameterMetadata.getBounds(name),
                enumValues = ParameterMetadata.getEnumValues(name)
            )
        }
    }
    
    override suspend fun getParameter(name: String): Parameter {
        val value = mockParameters[name] 
            ?: throw Exception("Parameter not found: $name")
        
        return Parameter(
            id = name,
            name = name,
            value = value,
            description = ParameterMetadata.getDescription(name),
            category = Parameter.ParameterCategory.ADVANCED,
            bounds = ParameterMetadata.getBounds(name),
            enumValues = ParameterMetadata.getEnumValues(name)
        )
    }
    
    override suspend fun setParameter(name: String, value: String) {
        mockParameters[name] = value
    }
    
    override suspend fun saveConfiguration() {
        // Simulate save
        kotlinx.coroutines.delay(100) // 0.1 seconds
    }
    
    override suspend fun resetConfiguration() {
        mockParameters.clear()
        mockParameters["arm"] = "0"
        mockParameters["throt_set"] = "0"
    }
    
    override suspend fun getFirmwareInfo(): FirmwareInfo {
        return FirmwareInfo(
            version = "ESCape32 v16.1 (Mock)",
            target = "STM32F072",
            bootloader = "v1.10"
        )
    }
}