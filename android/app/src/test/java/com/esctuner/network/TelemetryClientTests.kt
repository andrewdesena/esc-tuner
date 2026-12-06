package com.esctuner.network

import kotlinx.coroutines.test.*
import org.junit.Assert.*
import org.junit.Test

class TelemetryClientTests {
    @Test fun parsesBridgeUnits() {
        val sample = TelemetrySample.parse("""{"rpm":15000,"current":25.5,"voltage":11.2,"temperature":45}""")!!
        assertEquals(15000.0, sample.rpm!!, 0.001)
        assertEquals(25.5, sample.current!!, 0.001)
        assertEquals(11.2, sample.voltage!!, 0.001)
        assertEquals(45.0, sample.temperature!!, 0.001)
    }
    @Test fun rejectsMalformedAndDoesNotInventZeros() {
        listOf("", "OK", "{", "{}", "[]", """{"rpm":"bad","current":true}""").forEach { assertNull(TelemetrySample.parse(it)) }
        assertNull(TelemetrySample.parse("""{"voltage":12.4}""")!!.rpm)
    }
    @Test fun capsBurstAndCopiesSnapshots() {
        val history = TelemetryHistory(300)
        repeat(100000) { history.append(TelemetrySample(rpm = it.toDouble(), current = null, voltage = null, temperature = null)) }
        val snapshot = history.snapshot()
        assertEquals(300, snapshot.size)
        assertEquals(99700.0, snapshot.first().rpm!!, 0.001)
        history.clear()
        assertTrue(history.snapshot().isEmpty())
        assertEquals(300, snapshot.size)
    }
    @Test fun demoPublishesAndStopCancels() = runTest {
        val client = TelemetryWebSocketClient(this)
        client.startDemo()
        advanceTimeBy(350); runCurrent()
        assertTrue(client.state.value.live)
        assertTrue(client.state.value.status.contains("DEMO"))
        assertTrue(client.state.value.samples.size >= 3)
        client.stop()
        val snapshot = client.state.value
        advanceTimeBy(1000); runCurrent()
        assertEquals(snapshot, client.state.value)
        assertFalse(client.state.value.running)
    }
    @Test fun restartingKeepsOneProducer() = runTest {
        val client = TelemetryWebSocketClient(this)
        client.startDemo(); client.startDemo(); client.startDemo()
        advanceTimeBy(250); runCurrent()
        assertTrue(client.state.value.samples.size <= 4)
        client.stop()
    }
    @Test fun rejectsInvalidEndpoint() = runTest {
        val client = TelemetryWebSocketClient(this)
        client.startBridge("https://example.com")
        assertEquals("Invalid WebSocket URL", client.state.value.status)
        assertFalse(client.state.value.running)
    }
}
