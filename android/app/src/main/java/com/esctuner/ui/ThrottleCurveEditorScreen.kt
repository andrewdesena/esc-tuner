package com.esctuner.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.ContentCopy
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Save
import androidx.compose.material.icons.filled.Share
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.esctuner.models.ThrottleCurve
import com.esctuner.models.ThrottleCurvePoint
import com.esctuner.network.WiFiLinkerClient
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

/**
 * Throttle Curve Editor Screen
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ThrottleCurveEditorScreen(
    viewModel: ThrottleCurveViewModel = remember { ThrottleCurveViewModel() },
    onNavigateBack: () -> Unit = {}
) {
    val curve by viewModel.curve.collectAsState()
    val selectedPointId by viewModel.selectedPointId.collectAsState()
    val showExportDialog by viewModel.showExportDialog.collectAsState()
    val exportedJSON by viewModel.exportedJSON.collectAsState()
    
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Throttle Curve") },
                navigationIcon = {
                    IconButton(onClick = onNavigateBack) {
                        Icon(Icons.Default.Close, contentDescription = "Close")
                    }
                },
                actions = {
                    IconButton(onClick = { viewModel.showPresetsDialog() }) {
                        Icon(Icons.Default.Add, contentDescription = "Presets")
                    }
                }
            )
        }
    ) { paddingValues ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(paddingValues)
        ) {
            // Curve preview with draggable points
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(300.dp)
                    .padding(16.dp)
            ) {
                CurvePreviewCanvas(
                    curve = curve,
                    selectedPointId = selectedPointId,
                    onPointDrag = { pointId, input, output ->
                        viewModel.updatePointPosition(pointId, input, output)
                    },
                    onPointTap = { pointId ->
                        viewModel.selectPoint(pointId)
                    }
                )
            }
            
            Divider()
            
            // Controls
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .weight(1f)
                    .verticalScroll(rememberScrollState())
                    .padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                // Curve info
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = curve.name,
                        style = MaterialTheme.typography.headlineSmall
                    )
                    
                    Button(onClick = { viewModel.showPresetsDialog() }) {
                        Text("Presets")
                    }
                }
                
                // Point management
                Text(
                    text = "Control Points",
                    style = MaterialTheme.typography.titleMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                
                LazyColumn(
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    items(curve.points) { point ->
                        PointCard(
                            point = point,
                            isSelected = selectedPointId == point.id,
                            onSelect = { viewModel.selectPoint(point.id) },
                            onDelete = { viewModel.deletePoint(point.id) }
                        )
                    }
                }
                
                // Add point button
                Button(
                    onClick = {
                        val midInput = 50.0
                        val midOutput = curve.outputFor(midInput)
                        viewModel.addPoint(midInput, midOutput)
                    },
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Icon(Icons.Default.Add, contentDescription = null)
                    Spacer(modifier = Modifier.width(8.dp))
                    Text("Add Point")
                }
                
                Divider()
                
                // Action buttons
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Button(
                        onClick = { viewModel.saveToProfile() },
                        modifier = Modifier.weight(1f)
                    ) {
                        Icon(Icons.Default.Save, contentDescription = null)
                        Spacer(modifier = Modifier.width(4.dp))
                        Text("Save")
                    }
                    
                    OutlinedButton(
                        onClick = { viewModel.exportToJSON() },
                        modifier = Modifier.weight(1f)
                    ) {
                        Icon(Icons.Default.Share, contentDescription = null)
                        Spacer(modifier = Modifier.width(4.dp))
                        Text("Export")
                    }
                }
            }
        }
    }
    
    // Presets dialog
    if (showExportDialog) {
        AlertDialog(
            onDismissRequest = { viewModel.hideExportDialog() },
            title = { Text("Export JSON") },
            text = {
                Surface(
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(max = 300.dp),
                    color = MaterialTheme.colorScheme.surfaceVariant,
                    shape = MaterialTheme.shapes.small
                ) {
                    Text(
                        text = exportedJSON,
                        modifier = Modifier
                            .padding(16.dp)
                            .verticalScroll(rememberScrollState()),
                        fontFamily = FontFamily.Monospace,
                        style = MaterialTheme.typography.bodySmall
                    )
                }
            },
            confirmButton = {
                Button(
                    onClick = {
                        // Copy to clipboard
                        val context = LocalContext.current
                        val clipboard = context.getSystemService(android.content.Context.CLIPBOARD_SERVICE) as android.content.ClipboardManager
                        val clip = android.content.ClipData.newPlainText("Throttle Curve JSON", exportedJSON)
                        clipboard.setPrimaryClip(clip)
                        viewModel.hideExportDialog()
                    }
                ) {
                    Icon(Icons.Default.ContentCopy, contentDescription = null)
                    Spacer(modifier = Modifier.width(4.dp))
                    Text("Copy")
                }
            },
            dismissButton = {
                TextButton(onClick = { viewModel.hideExportDialog() }) {
                    Text("Close")
                }
            }
        )
    }
}

/**
 * Curve preview canvas with draggable points
 */
@Composable
fun CurvePreviewCanvas(
    curve: ThrottleCurve,
    selectedPointId: String?,
    onPointDrag: (String, Double, Double) -> Unit,
    onPointTap: (String) -> Unit
) {
    Canvas(
        modifier = Modifier
            .fillMaxSize()
            .pointerInput(curve) {
                detectTapGestures { offset ->
                    // Check if tap is near any point
                    val tappedPoint = curve.points.find { point ->
                        val pointX = size.width * (point.inputPercent / 100f)
                        val pointY = size.height * (1f - point.outputPercent.toFloat() / 100f)
                        val distance = kotlin.math.sqrt(
                            ((offset.x - pointX) * (offset.x - pointX) + 
                             (offset.y - pointY) * (offset.y - pointY)).toDouble()
                        )
                        distance < 30.dp.toPx()
                    }
                    tappedPoint?.let { onPointTap(it.id) }
                }
            }
    ) {
        val width = size.width
        val height = size.height
        
        // Draw grid
        drawGrid(width, height)
        
        // Draw curve
        drawCurve(curve, width, height)
        
        // Draw axes
        drawAxes(width, height)
        
        // Draw control points
        curve.points.forEach { point ->
            val x = width * (point.inputPercent / 100f)
            val y = height * (1f - point.outputPercent.toFloat() / 100f)
            val radius = if (selectedPointId == point.id) 12.dp.toPx() else 10.dp.toPx()
            val color = if (selectedPointId == point.id) Color(0xFFFFA500) else Color.Blue
            
            drawCircle(
                color = color,
                radius = radius,
                center = Offset(x, y)
            )
            drawCircle(
                color = Color.White,
                radius = radius,
                center = Offset(x, y),
                style = Stroke(width = 2.dp.toPx())
            )
        }
    }
}

private fun androidx.compose.ui.graphics.drawscope.DrawScope.drawGrid(width: Float, height: Float) {
    val gridColor = Color.Gray.copy(alpha = 0.2f)
    val strokeWidth = 0.5.dp.toPx()
    
    // Vertical lines
    for (i in 0..10) {
        val x = width * i / 10f
        drawLine(
            color = gridColor,
            start = Offset(x, 0f),
            end = Offset(x, height),
            strokeWidth = strokeWidth
        )
    }
    
    // Horizontal lines
    for (i in 0..10) {
        val y = height * i / 10f
        drawLine(
            color = gridColor,
            start = Offset(0f, y),
            end = Offset(width, y),
            strokeWidth = strokeWidth
        )
    }
}

private fun androidx.compose.ui.graphics.drawscope.DrawScope.drawCurve(
    curve: ThrottleCurve,
    width: Float,
    height: Float
) {
    val samples = curve.samplePoints(count = 100)
    if (samples.size <= 1) return
    
    val path = Path()
    samples.forEachIndexed { index, (input, output) ->
        val x = width * (input / 100f)
        val y = height * (1f - output.toFloat() / 100f)
        
        if (index == 0) {
            path.moveTo(x, y)
        } else {
            path.lineTo(x, y)
        }
    }
    
    // Draw curve line
    drawPath(
        path = path,
        color = Color.Blue,
        style = Stroke(width = 3.dp.toPx())
    )
    
    // Fill area under curve with gradient
    val fillPath = Path().apply {
        moveTo(0f, height)
        lineTo(0f, height * (1f - samples.first().second.toFloat() / 100f))
        samples.forEach { (input, output) ->
            val x = width * (input / 100f)
            val y = height * (1f - output.toFloat() / 100f)
            lineTo(x, y)
        }
        lineTo(width, height)
        close()
    }
    
    drawPath(
        path = fillPath,
        brush = Brush.verticalGradient(
            colors = listOf(
                Color.Blue.copy(alpha = 0.3f),
                Color.Blue.copy(alpha = 0.05f)
            )
        )
    )
}

private fun androidx.compose.ui.graphics.drawscope.DrawScope.drawAxes(width: Float, height: Float) {
    val axisColor = Color.Gray
    val strokeWidth = 1.dp.toPx()
    
    // X axis
    drawLine(
        color = axisColor,
        start = Offset(0f, height),
        end = Offset(width, height),
        strokeWidth = strokeWidth
    )
    
    // Y axis
    drawLine(
        color = axisColor,
        start = Offset(0f, 0f),
        end = Offset(0f, height),
        strokeWidth = strokeWidth
    )
}

/**
 * Point card for displaying and managing curve points
 */
@Composable
fun PointCard(
    point: ThrottleCurvePoint,
    isSelected: Boolean,
    onSelect: () -> Unit,
    onDelete: () -> Unit
) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .pointerInput(point) {
                detectTapGestures { onSelect() }
            },
        colors = CardDefaults.cardColors(
            containerColor = if (isSelected) {
                MaterialTheme.colorScheme.primaryContainer
            } else {
                MaterialTheme.colorScheme.surface
            }
        )
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(12.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column {
                Text(
                    text = String.format("Input: %.1f%%", point.inputPercent),
                    style = MaterialTheme.typography.bodyMedium
                )
                Text(
                    text = String.format("Output: %.1f%%", point.outputPercent),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            
            if (isSelected) {
                IconButton(onClick = onDelete) {
                    Icon(
                        imageVector = Icons.Default.Delete,
                        contentDescription = "Delete point",
                        tint = MaterialTheme.colorScheme.error
                    )
                }
            }
        }
    }
}

/**
 * ViewModel for Throttle Curve Editor
 */
class ThrottleCurveViewModel(
    private val client: WiFiLinkerClient? = null
) : ViewModel() {
    
    private val _curve = MutableStateFlow(ThrottleCurve())
    val curve: StateFlow<ThrottleCurve> = _curve.asStateFlow()
    
    private val _selectedPointId = MutableStateFlow<String?>(null)
    val selectedPointId: StateFlow<String?> = _selectedPointId.asStateFlow()
    
    private val _showExportDialog = MutableStateFlow(false)
    val showExportDialog: StateFlow<Boolean> = _showExportDialog.asStateFlow()
    
    private val _exportedJSON = MutableStateFlow("")
    val exportedJSON: StateFlow<String> = _exportedJSON.asStateFlow()
    
    /**
     * Select a point
     */
    fun selectPoint(pointId: String) {
        _selectedPointId.value = pointId
    }
    
    /**
     * Update point position (dragging)
     */
    fun updatePointPosition(pointId: String, inputPercent: Double, outputPercent: Double) {
        _curve.value.movePoint(pointId, inputPercent, outputPercent)
    }
    
    /**
     * Add a new point
     */
    fun addPoint(inputPercent: Double, outputPercent: Double) {
        _curve.value.addPoint(inputPercent, outputPercent)
    }
    
    /**
     * Delete a point
     */
    fun deletePoint(pointId: String) {
        _curve.value.removePoint(pointId)
        if (_selectedPointId.value == pointId) {
            _selectedPointId.value = null
        }
    }
    
    /**
     * Apply a preset curve
     */
    fun applyPreset(preset: ThrottleCurve) {
        _curve.value = preset
        _selectedPointId.value = null
    }
    
    /**
     * Show presets dialog
     */
    fun showPresetsDialog() {
        // In a full implementation, this would show a dialog with preset options
        // For now, we'll just apply the aggressive preset as an example
        applyPreset(ThrottleCurve.aggressiveCurve())
    }
    
    /**
     * Save curve to profile
     */
    fun saveToProfile() {
        viewModelScope.launch {
            try {
                client?.setParameter("throttle_curve", _curve.value.toPrettyJSON())
                // TODO: Show success message
            } catch (e: Exception) {
                // TODO: Show error message
            }
        }
    }
    
    /**
     * Export curve to JSON
     */
    fun exportToJSON() {
        _exportedJSON.value = _curve.value.toPrettyJSON()
        _showExportDialog.value = true
    }
    
    /**
     * Hide export dialog
     */
    fun hideExportDialog() {
        _showExportDialog.value = false
    }
}