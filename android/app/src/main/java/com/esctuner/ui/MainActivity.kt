package com.esctuner.ui

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.esctuner.network.*
import com.esctuner.viewmodels.WizardViewModel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme {
                ESCTunerApp()
            }
        }
    }
}

@Composable
fun ESCTunerApp() {
    val viewModel = remember { ESCTunerViewModel() }
    val connectionState by viewModel.connectionState.collectAsState()
    val parameters by viewModel.parameters.collectAsState()
    val showWizard by viewModel.showWizard.collectAsState()
    
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("ESC Tuner") },
                actions = {
                    IconButton(onClick = { viewModel.toggleConnection() }) {
                        Icon(
                            imageVector = if (connectionState is ConnectionState.Connected) {
                                Icons.Default.Wifi
                            } else {
                                Icons.Default.WifiOff
                            },
                            contentDescription = "Connection"
                        )
                    }
                }
            )
        }
    ) { paddingValues ->
        Box(
            modifier = Modifier
                .fillMaxSize()
                .padding(paddingValues)
        ) {
            when (connectionState) {
                is ConnectionState.Disconnected -> DisconnectedView(
                    onConnect = { viewModel.connect() }
                )
                is ConnectionState.Connecting -> ConnectingView()
                is ConnectionState.Connected -> ConnectedView(
                    parameters = parameters,
                    onParameterChange = { param, value -> viewModel.setParameter(param, value) },
                    onRefresh = { viewModel.refreshParameters() },
                    onShowWizard = { viewModel.showWizard() }
                )
                is ConnectionState.Error -> ErrorView(
                    message = (connectionState as ConnectionState.Error).message,
                    onRetry = { viewModel.connect() }
                )
            }
        }
    }
    
    // Show wizard as dialog/sheet
    if (showWizard) {
        val wizardViewModel = remember { WizardViewModel(viewModel.client) }
        
        GuidedSetupWizardScreen(
            viewModel = wizardViewModel,
            onDismiss = { 
                viewModel.hideWizard()
                viewModel.refreshParameters()
            }
        )
    }
}

@Composable
fun DisconnectedView(onConnect: () -> Unit) {
    Column(
        modifier = Modifier.fillMaxSize(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Icon(
            imageVector = Icons.Default.WifiOff,
            contentDescription = null,
            modifier = Modifier.size(64.dp),
            tint = MaterialTheme.colorScheme.onSurfaceVariant
        )
        
        Spacer(modifier = Modifier.height(16.dp))
        
        Text(
            text = "Not Connected",
            style = MaterialTheme.typography.headlineMedium
        )
        
        Spacer(modifier = Modifier.height(8.dp))
        
        Text(
            text = "Connect to your WiFi Linker to start tuning",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
            modifier = Modifier.padding(horizontal = 32.dp)
        )
        
        Spacer(modifier = Modifier.height(24.dp))
        
        Button(onClick = onConnect) {
            Text("Connect")
        }
    }
}

@Composable
fun ConnectingView() {
    Column(
        modifier = Modifier.fillMaxSize(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        CircularProgressIndicator()
        
        Spacer(modifier = Modifier.height(16.dp))
        
        Text(
            text = "Connecting...",
            style = MaterialTheme.typography.headlineMedium
        )
    }
}

@Composable
fun ConnectedView(
    parameters: List<Parameter>,
    onParameterChange: (Parameter, String) -> Unit,
    onRefresh: () -> Unit,
    onShowWizard: () -> Unit
) {
    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        item {
            // Wizard button
            Card(
                modifier = Modifier.fillMaxWidth(),
                colors = CardDefaults.cardColors(
                    containerColor = MaterialTheme.colorScheme.primaryContainer
                )
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(
                        imageVector = Icons.Default.AutoFixHigh,
                        contentDescription = null,
                        tint = MaterialTheme.colorScheme.primary
                    )
                    
                    Spacer(modifier = Modifier.width(16.dp))
                    
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = "Guided Setup Wizard",
                            style = MaterialTheme.typography.titleMedium
                        )
                        Text(
                            text = "Get started with a preset tune",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                    
                    Button(onClick = onShowWizard) {
                        Text("Start")
                    }
                }
            }
        }
        
        item {
            Text(
                text = "Parameters",
                style = MaterialTheme.typography.headlineSmall
            )
        }
        
        items(parameters) { parameter ->
            ParameterCard(
                parameter = parameter,
                onValueChange = { newValue -> onParameterChange(parameter, newValue) }
            )
        }
    }
}

@Composable
fun ParameterCard(
    parameter: Parameter,
    onValueChange: (String) -> Unit
) {
    var isEditing by remember { mutableStateOf(false) }
    var editingValue by remember { mutableStateOf(parameter.value) }
    
    Card(
        modifier = Modifier.fillMaxWidth()
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(16.dp)
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column {
                    Text(
                        text = parameter.name,
                        style = MaterialTheme.typography.titleMedium
                    )
                    
                    Text(
                        text = parameter.category.name,
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                
                if (!isEditing) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Text(
                            text = parameter.value,
                            style = MaterialTheme.typography.bodyLarge.copy(
                                fontFamily = FontFamily.Monospace
                            ),
                            color = MaterialTheme.colorScheme.primary
                        )
                        
                        IconButton(onClick = { isEditing = true }) {
                            Icon(
                                imageVector = Icons.Default.Edit,
                                contentDescription = "Edit"
                            )
                        }
                    }
                }
            }
            
            if (isEditing) {
                Spacer(modifier = Modifier.height(8.dp))
                
                OutlinedTextField(
                    value = editingValue,
                    onValueChange = { editingValue = it },
                    label = { Text("Value") },
                    modifier = Modifier.fillMaxWidth()
                )
                
                Spacer(modifier = Modifier.height(8.dp))
                
                Row(
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Button(
                        onClick = {
                            onValueChange(editingValue)
                            isEditing = false
                        }
                    ) {
                        Text("Save")
                    }
                    
                    OutlinedButton(
                        onClick = {
                            editingValue = parameter.value
                            isEditing = false
                        }
                    ) {
                        Text("Cancel")
                    }
                }
            }
        }
    }
}

@Composable
fun ErrorView(message: String, onRetry: () -> Unit) {
    Column(
        modifier = Modifier.fillMaxSize(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Icon(
            imageVector = Icons.Default.Warning,
            contentDescription = null,
            modifier = Modifier.size(64.dp),
            tint = MaterialTheme.colorScheme.error
        )
        
        Spacer(modifier = Modifier.height(16.dp))
        
        Text(
            text = "Connection Error",
            style = MaterialTheme.typography.headlineMedium
        )
        
        Spacer(modifier = Modifier.height(8.dp))
        
        Text(
            text = message,
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
            modifier = Modifier.padding(horizontal = 32.dp)
        )
        
        Spacer(modifier = Modifier.height(24.dp))
        
        Button(onClick = onRetry) {
            Text("Retry")
        }
    }
}

// MARK: - ViewModel

class ESCTunerViewModel : ViewModel() {
    val client: WiFiLinkerClient = MockWiFiLinkerClient()
    
    private val _connectionState = MutableStateFlow<ConnectionState>(ConnectionState.Disconnected)
    val connectionState: StateFlow<ConnectionState> = _connectionState.asStateFlow()
    
    private val _parameters = MutableStateFlow<List<Parameter>>(emptyList())
    val parameters: StateFlow<List<Parameter>> = _parameters.asStateFlow()
    
    private val _showWizard = MutableStateFlow(false)
    val showWizard: StateFlow<Boolean> = _showWizard.asStateFlow()
    
    init {
        viewModelScope.launch {
            client.connectionState.collect { state ->
                _connectionState.value = state
            }
        }
    }
    
    fun connect() {
        viewModelScope.launch {
            try {
                client.connect()
                refreshParameters()
            } catch (e: Exception) {
                _connectionState.value = ConnectionState.Error(e.message ?: "Unknown error")
            }
        }
    }
    
    fun disconnect() {
        client.disconnect()
        _parameters.value = emptyList()
    }
    
    fun toggleConnection() {
        when (_connectionState.value) {
            is ConnectionState.Connected -> disconnect()
            else -> connect()
        }
    }
    
    fun refreshParameters() {
        viewModelScope.launch {
            try {
                _parameters.value = client.getAllParameters()
            } catch (e: Exception) {
                // Handle error
            }
        }
    }
    
    fun setParameter(parameter: Parameter, value: String) {
        viewModelScope.launch {
            try {
                client.setParameter(parameter.name, value)
                
                // Update local state
                val updatedParams = _parameters.value.toMutableList()
                val index = updatedParams.indexOfFirst { it.id == parameter.id }
                if (index != -1) {
                    updatedParams[index] = parameter.copy(value = value)
                    _parameters.value = updatedParams
                }
            } catch (e: Exception) {
                // Handle error
            }
        }
    }
    
    fun showWizard() {
        _showWizard.value = true
    }
    
    fun hideWizard() {
        _showWizard.value = false
    }
}