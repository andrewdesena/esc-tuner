package com.esctuner.ui

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowUpward
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.FileDownload
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import com.esctuner.network.Profile
import com.esctuner.services.ProfileExportImportService
import com.esctuner.services.ProfileStorageService

/**
 * Profile export/import screen
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ProfileExportImportScreen(
    viewModel: MainViewModel,
    onNavigateBack: () -> Unit
) {
    val context = LocalContext.current
    val exportImportService = remember { ProfileExportImportService(context) }
    val storageService = remember { ProfileStorageService(context) }
    
    var profiles by remember { mutableStateOf(storageService.getAllProfiles()) }
    var selectedProfileForExport by remember { mutableStateOf<Profile?>(null) }
    var importedProfile by remember { mutableStateOf<Profile?>(null) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var showSuccess by remember { mutableStateOf(false) }
    
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Export / Import") },
                navigationIcon = {
                    IconButton(onClick = onNavigateBack) {
                        Text("←")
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
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            // Export section
            item {
                Text(
                    text = "Export Profiles",
                    style = MaterialTheme.typography.titleMedium
                )
            }
            
            if (profiles.isEmpty()) {
                item {
                    Card {
                        Text(
                            text = "No profiles saved yet",
                            modifier = Modifier.padding(16.dp),
                            style = MaterialTheme.typography.bodyMedium
                        )
                    }
                }
            } else {
                items(profiles) { profile ->
                    ProfileExportCard(
                        profile = profile,
                        onExport = {
                            try {
                                exportImportService.shareProfile(profile)
                                showSuccess = true
                            } catch (e: Exception) {
                                errorMessage = e.message
                            }
                        }
                    )
                }
            }
            
            // Import section
            item {
                Spacer(modifier = Modifier.height(16.dp))
                Text(
                    text = "Import Profile",
                    style = MaterialTheme.typography.titleMedium
                )
            }
            
            item {
                Button(
                    onClick = {
                        // In a real app, this would open a file picker
                        // For demo, we'll simulate importing a profile
                        val demoProfile = Profile(
                            name = "Imported Demo Profile",
                            description = "Demo profile imported from JSON",
                            motorSpec = Profile.MotorSpec(kv = 1700, poleCount = 12),
                            parameters = mutableMapOf(
                                "arm" to "0",
                                "throt_set" to "1500",
                                "timing" to "20"
                            )
                        )
                        
                        // Add to storage
                        storageService.saveProfile(demoProfile)
                        profiles = storageService.getAllProfiles()
                        importedProfile = demoProfile
                        showSuccess = true
                    },
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Icon(Icons.Default.FileDownload, contentDescription = null)
                    Spacer(modifier = Modifier.width(8.dp))
                    Text("Import from JSON File")
                }
            }
            
            // Show imported profile
            importedProfile?.let { profile ->
                item {
                    Card(
                        colors = CardDefaults.cardColors(
                            containerColor = MaterialTheme.colorScheme.primaryContainer
                        )
                    ) {
                        Column(
                            modifier = Modifier.padding(16.dp)
                        ) {
                            Text(
                                text = "✓ Profile Imported",
                                style = MaterialTheme.typography.titleSmall,
                                color = MaterialTheme.colorScheme.primary
                            )
                            Spacer(modifier = Modifier.height(8.dp))
                            Text(profile.name)
                            Text(
                                text = "Parameters: ${profile.parameters.size}",
                                style = MaterialTheme.typography.bodySmall
                            )
                            Spacer(modifier = Modifier.height(8.dp))
                            Button(
                                onClick = {
                                    viewModel.applyProfile(profile)
                                    showSuccess = true
                                },
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Icon(Icons.Default.Check, contentDescription = null)
                                Spacer(modifier = Modifier.width(8.dp))
                                Text("Apply to ESC")
                            }
                        }
                    }
                }
            }
        }
    }
    
    // Success snackbar
    if (showSuccess) {
        LaunchedEffect(Unit) {
            kotlinx.coroutines.delay(2000)
            showSuccess = false
        }
        SnackbarHost(
            hostState = remember { SnackbarHostState() },
            snackbarData = SnackbarHostState().createSnackbarData("Operation successful")
        )
    }
    
    // Error dialog
    errorMessage?.let { message ->
        AlertDialog(
            onDismissRequest = { errorMessage = null },
            title = { Text("Error") },
            text = { Text(message) },
            confirmButton = {
                TextButton(onClick = { errorMessage = null }) {
                    Text("OK")
                }
            }
        )
    }
}

@Composable
fun ProfileExportCard(
    profile: Profile,
    onExport: () -> Unit
) {
    Card(
        modifier = Modifier.fillMaxWidth()
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(16.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(
                modifier = Modifier.weight(1f)
            ) {
                Text(
                    text = profile.name,
                    style = MaterialTheme.typography.titleSmall
                )
                Text(
                    text = profile.description,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                Text(
                    text = "KV: ${profile.motorSpec.kv} | Poles: ${profile.motorSpec.poleCount}",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            
            IconButton(onClick = onExport) {
                Icon(
                    Icons.Default.ArrowUpward,
                    contentDescription = "Export profile",
                    tint = MaterialTheme.colorScheme.primary
                )
            }
        }
    }
}