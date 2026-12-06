package com.esctuner.ui

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Info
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
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ParameterListScreen(
    viewModel: ParameterListViewModel,
    onNavigateBack: () -> Unit,
    onParameterSelected: (Parameter) -> Unit
) {
    val parameters by viewModel.parameters.collectAsState()
    val selectedCategory by viewModel.selectedCategory.collectAsState()
    val searchText by viewModel.searchText.collectAsState()
    
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Parameters") },
                navigationIcon = {
                    IconButton(onClick = onNavigateBack) {
                        Icon(Icons.Default.ArrowBack, contentDescription = "Back")
                    }
                },
                actions = {
                    // Category filter dropdown
                    var expanded by remember { mutableStateOf(false) }
                    IconButton(onClick = { expanded = true }) {
                        Icon(Icons.Default.Info, contentDescription = "Filter")
                    }
                    
                    DropdownMenu(
                        expanded = expanded,
                        onDismissRequest = { expanded = false }
                    ) {
                        DropdownMenuItem(
                            text = { Text("All Categories") },
                            onClick = {
                                viewModel.setCategory(null)
                                expanded = false
                            }
                        )
                        
                        Parameter.ParameterCategory.values().forEach { category ->
                            DropdownMenuItem(
                                text = { Text(category.name) },
                                onClick = {
                                    viewModel.setCategory(category)
                                    expanded = false
                                }
                            )
                        }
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
            // Search bar
            OutlinedTextField(
                value = searchText,
                onValueChange = { viewModel.setSearchText(it) },
                placeholder = { Text("Search parameters...") },
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(16.dp)
            )
            
            // Parameter list
            LazyColumn(
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(16.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                val groupedParams = parameters
                    .filter { param ->
                        (selectedCategory == null || param.category == selectedCategory) &&
                        (searchText.isEmpty() || 
                         param.name.contains(searchText, ignoreCase = true) ||
                         (param.description?.contains(searchText, ignoreCase = true) == true))
                    }
                    .groupBy { it.category }
                
                groupedParams.forEach { (category, params) ->
                    item {
                        Text(
                            text = category.name,
                            style = MaterialTheme.typography.titleMedium,
                            modifier = Modifier.padding(vertical = 8.dp)
                        )
                    }
                    
                    items(params) { parameter ->
                        ParameterCard(
                            parameter = parameter,
                            onClick = { onParameterSelected(parameter) }
                        )
                    }
                }
            }
        }
    }
}

@Composable
fun ParameterCard(
    parameter: Parameter,
    onClick: () -> Unit
) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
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
                Text(
                    text = parameter.name,
                    style = MaterialTheme.typography.titleMedium
                )
                
                Text(
                    text = parameter.value,
                    style = MaterialTheme.typography.bodyLarge.copy(
                        fontFamily = FontFamily.Monospace
                    ),
                    color = MaterialTheme.colorScheme.primary,
                    modifier = Modifier
                        .padding(horizontal = 8.dp, vertical = 4.dp)
                        .padding(
                            horizontal = 8.dp,
                            vertical = 4.dp
                        )
                )
            }
            
            parameter.description?.let { description ->
                Spacer(modifier = Modifier.height(4.dp))
                Text(
                    text = description,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 2
                )
            }
            
            parameter.bounds?.let { bounds ->
                Spacer(modifier = Modifier.height(4.dp))
                Text(
                    text = "Range: ${bounds.min} - ${bounds.max}",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ParameterDetailScreen(
    parameter: Parameter,
    viewModel: ParameterListViewModel,
    onNavigateBack: () -> Unit
) {
    var isEditing by remember { mutableStateOf(false) }
    var editingValue by remember { mutableStateOf(parameter.value) }
    var showSaveConfirmation by remember { mutableStateOf(false) }
    
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(parameter.name) },
                navigationIcon = {
                    IconButton(onClick = onNavigateBack) {
                        Icon(Icons.Default.ArrowBack, contentDescription = "Back")
                    }
                }
            )
        }
    ) { paddingValues ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(paddingValues)
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            item {
                Card {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(16.dp)
                    ) {
                        Text(
                            text = "Parameter",
                            style = MaterialTheme.typography.titleMedium
                        )
                        Spacer(modifier = Modifier.height(8.dp))
                        
                        DetailRow("Name", parameter.name)
                        DetailRow("Category", parameter.category.name)
                    }
                }
            }
            
            item {
                Card {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(16.dp)
                    ) {
                        Text(
                            text = "Current Value",
                            style = MaterialTheme.typography.titleMedium
                        )
                        Spacer(modifier = Modifier.height(8.dp))
                        
                        if (!isEditing) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text(
                                    text = parameter.value,
                                    style = MaterialTheme.typography.headlineMedium.copy(
                                        fontFamily = FontFamily.Monospace
                                    ),
                                    color = MaterialTheme.colorScheme.primary
                                )
                                
                                IconButton(onClick = { isEditing = true }) {
                                    Icon(Icons.Default.Edit, contentDescription = "Edit")
                                }
                            }
                        } else {
                            OutlinedTextField(
                                value = editingValue,
                                onValueChange = { editingValue = it },
                                label = { Text("Value") },
                                modifier = Modifier.fillMaxWidth()
                            )
                            
                            parameter.bounds?.let { bounds ->
                                Text(
                                    text = "Valid range: ${bounds.min} to ${bounds.max}",
                                    style = MaterialTheme.typography.bodySmall,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                    modifier = Modifier.padding(top = 8.dp)
                                )
                            }
                            
                            Spacer(modifier = Modifier.height(8.dp))
                            
                            Row(
                                horizontalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                Button(
                                    onClick = {
                                        viewModel.setParameter(parameter, editingValue)
                                        isEditing = false
                                        showSaveConfirmation = true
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
            
            parameter.description?.let { description ->
                item {
                    Card {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(16.dp)
                        ) {
                            Text(
                                text = "What This Does",
                                style = MaterialTheme.typography.titleMedium
                            )
                            Spacer(modifier = Modifier.height(8.dp))
                            Text(
                                text = description,
                                style = MaterialTheme.typography.bodyMedium
                            )
                        }
                    }
                }
            }
            
            parameter.bounds?.let { bounds ->
                item {
                    Card {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(16.dp)
                        ) {
                            Text(
                                text = "Bounds",
                                style = MaterialTheme.typography.titleMedium
                            )
                            Spacer(modifier = Modifier.height(8.dp))
                            
                            DetailRow("Minimum", bounds.min)
                            DetailRow("Maximum", bounds.max)
                        }
                    }
                }
            }
            
            if (parameter.enumValues.isNotEmpty()) {
                item {
                    Card {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(16.dp)
                        ) {
                            Text(
                                text = "Valid Values",
                                style = MaterialTheme.typography.titleMedium
                            )
                            Spacer(modifier = Modifier.height(8.dp))
                            
                            parameter.enumValues.forEach { value ->
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(vertical = 4.dp),
                                    horizontalArrangement = Arrangement.SpaceBetween
                                ) {
                                    Text(
                                        text = value,
                                        style = MaterialTheme.typography.bodyMedium.copy(
                                            fontFamily = FontFamily.Monospace
                                        )
                                    )
                                    
                                    if (value == parameter.value) {
                                        Text(
                                            text = "✓",
                                            color = MaterialTheme.colorScheme.primary
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    
    if (showSaveConfirmation) {
        AlertDialog(
            onDismissRequest = { showSaveConfirmation = false },
            title = { Text("Parameter Updated") },
            text = { Text("Parameter '${parameter.name}' has been updated") },
            confirmButton = {
                TextButton(onClick = { showSaveConfirmation = false }) {
                    Text("OK")
                }
            }
        )
    }
}

@Composable
fun DetailRow(label: String, value: String) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = 4.dp),
        horizontalArrangement = Arrangement.SpaceBetween
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
        Text(
            text = value,
            style = MaterialTheme.typography.bodyMedium
        )
    }
}

// MARK: - ViewModel

class ParameterListViewModel : ViewModel() {
    private val client: WiFiLinkerClient = MockWiFiLinkerClient()
    
    private val _parameters = MutableStateFlow<List<Parameter>>(emptyList())
    val parameters: StateFlow<List<Parameter>> = _parameters.asStateFlow()
    
    private val _selectedCategory = MutableStateFlow<Parameter.ParameterCategory?>(null)
    val selectedCategory: StateFlow<Parameter.ParameterCategory?> = _selectedCategory.asStateFlow()
    
    private val _searchText = MutableStateFlow("")
    val searchText: StateFlow<String> = _searchText.asStateFlow()
    
    init {
        loadParameters()
    }
    
    fun loadParameters() {
        viewModelScope.launch {
            try {
                _parameters.value = client.getAllParameters()
            } catch (e: Exception) {
                // Handle error
            }
        }
    }
    
    fun setCategory(category: Parameter.ParameterCategory?) {
        _selectedCategory.value = category
    }
    
    fun setSearchText(text: String) {
        _searchText.value = text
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
}