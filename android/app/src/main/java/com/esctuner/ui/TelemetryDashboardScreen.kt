package com.esctuner.ui

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.esctuner.network.*
import com.github.mikephil.charting.charts.LineChart
import com.github.mikephil.charting.components.XAxis
import com.github.mikephil.charting.data.Entry
import com.github.mikephil.charting.data.LineData
import com.github.mikephil.charting.data.LineDataSet

/** Embed in the app navigation. Composition/lifecycle owns collection and socket work. */
@Composable
fun TelemetryDashboardScreen() {
    val scope = rememberCoroutineScope()
    val client = remember { TelemetryWebSocketClient(scope) }
    val state by client.state.collectAsState()
    var endpoint by remember { mutableStateOf("ws://192.168.4.1/ws") }
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    DisposableEffect(client, lifecycle) {
        val observer = LifecycleEventObserver { _, event -> if (event == Lifecycle.Event.ON_STOP) client.stop() }
        lifecycle.addObserver(observer)
        onDispose { lifecycle.removeObserver(observer); client.stop() }
    }
    LazyColumn(Modifier.fillMaxSize().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        item { Text("Telemetry", style = MaterialTheme.typography.headlineMedium) }
        item { Text("Stock WiFi Linker has no documented telemetry stream. Bridge requires compatible JSON; demo is simulated.") }
        item { OutlinedTextField(value = endpoint, onValueChange = { endpoint = it }, label = { Text("JSON bridge WebSocket URL") }) }
        item {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Button(onClick = { client.startDemo() }) { Text("Demo") }
                Button(onClick = { client.startBridge(endpoint) }) { Text("Bridge") }
                Button(onClick = { client.stop() }, enabled = state.running) { Text("Stop") }
            }
        }
        item { Text(state.status) }
        TelemetryType.values().forEach { type ->
            item(key = type.name) {
                Card(Modifier.fillMaxWidth()) {
                    Column(Modifier.padding(12.dp)) {
                        Text(type.displayName, style = MaterialTheme.typography.titleMedium)
                        val latest = state.samples.lastOrNull()?.let { type.value(it) }
                        Text(if (state.live) latest?.let { String.format("%.1f", it) } ?: "—" else "— stale / waiting")
                        val start = state.samples.firstOrNull()?.timestamp ?: 0L
                        val entries = state.samples.mapNotNull { s -> type.value(s)?.let { Entry((s.timestamp - start) / 1000f, it.toFloat()) } }
                        AndroidView(modifier = Modifier.fillMaxWidth().height(160.dp), factory = { context ->
                            LineChart(context).apply {
                                description.isEnabled = false; legend.isEnabled = false
                                axisRight.isEnabled = false; xAxis.position = XAxis.XAxisPosition.BOTTOM
                                setTouchEnabled(false); setNoDataText("Waiting for telemetry")
                            }
                        }, update = { chart ->
                            if (entries.isEmpty()) chart.clear() else {
                                val dataset = LineDataSet(entries, type.displayName).apply {
                                    color = Color(0xFF1976D2).toArgb(); lineWidth = 2f
                                    setDrawCircles(false); setDrawValues(false)
                                }
                                chart.data = LineData(dataset)
                                chart.notifyDataSetChanged(); chart.invalidate()
                            }
                        })
                        Text("Elapsed seconds")
                    }
                }
            }
        }
    }
}
