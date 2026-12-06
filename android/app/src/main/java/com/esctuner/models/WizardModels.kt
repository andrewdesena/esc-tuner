package com.esctuner.models

/**
 * Vehicle type selection for guided setup wizard
 */
enum class VehicleType(val displayName: String, val description: String) {
    CRAWLER("Crawler", "Slow, precise control for rock crawling and technical terrain"),
    BASHER("Basher", "Balanced power for jumps, bumps, and general off-road use"),
    DRIFT("Drift", "Smooth, predictable throttle for drifting and controlled slides");
    
    companion object {
        fun allTypes(): List<VehicleType> = values().toList()
    }
}

/**
 * Preset parameter configurations for different vehicle types
 */
data class PresetTune(
    val vehicleType: VehicleType,
    val name: String,
    val description: String,
    val parameters: Map<String, String>
) {
    companion object {
        /**
         * Crawler preset: slow, precise, low power
         */
        val CRAWLER = PresetTune(
            vehicleType = VehicleType.CRAWLER,
            name = "Crawler Preset",
            description = "Slow speed, high torque, smooth throttle response for technical crawling",
            parameters = mapOf(
                "throt_mode" to "0",           // Standard throttle mode
                "throt_set" to "35",           // Low throttle set (35%)
                "throt_rev" to "0",            // No reverse override
                "throt_ztc" to "1",            // Zero throttle cutoff enabled
                "timing" to "15",              // Low timing for torque
                "duty_spup" to "8",            // Slow startup
                "duty_ramp" to "12",           // Gentle acceleration ramp
                "damp" to "1",                 // Damping enabled for smooth control
                "prot_sens" to "3",            // Medium protection sensitivity
                "sine_range" to "50",          // Medium sine range
                "sine_power" to "60"           // Medium sine power
            )
        )
        
        /**
         * Basher preset: balanced power and response
         */
        val BASHER = PresetTune(
            vehicleType = VehicleType.BASHER,
            name = "Basher Preset",
            description = "Balanced power and response for jumps, bumps, and general off-road driving",
            parameters = mapOf(
                "throt_mode" to "2",           // Enhanced throttle mode
                "throt_set" to "65",           // Higher throttle set (65%)
                "throt_rev" to "1",            // 75% reverse
                "throt_ztc" to "0",            // Zero throttle cutoff disabled
                "timing" to "25",              // Medium timing for power
                "duty_spup" to "15",           // Medium startup
                "duty_ramp" to "20",           // Medium acceleration ramp
                "damp" to "0",                 // Damping disabled for responsiveness
                "prot_sens" to "2",            // Low-medium protection
                "sine_range" to "70",          // Higher sine range
                "sine_power" to "75"           // Higher sine power
            )
        )
        
        /**
         * Drift preset: smooth, predictable throttle
         */
        val DRIFT = PresetTune(
            vehicleType = VehicleType.DRIFT,
            name = "Drift Preset",
            description = "Smooth throttle response and predictable power for drifting",
            parameters = mapOf(
                "throt_mode" to "1",           // Smooth throttle mode
                "throt_set" to "50",           // Medium throttle set (50%)
                "throt_rev" to "0",            // No reverse override
                "throt_ztc" to "1",            // Zero throttle cutoff enabled
                "timing" to "20",              // Medium-low timing
                "duty_spup" to "10",           // Slow-medium startup
                "duty_ramp" to "15",           // Smooth acceleration ramp
                "damp" to "1",                 // Damping enabled for smooth control
                "prot_sens" to "2",            // Low-medium protection
                "sine_range" to "60",          // Medium-high sine range
                "sine_power" to "65"           // Medium sine power
            )
        )
        
        /**
         * Get preset for a specific vehicle type
         */
        fun getPresetFor(vehicleType: VehicleType): PresetTune {
            return when (vehicleType) {
                VehicleType.CRAWLER -> CRAWLER
                VehicleType.BASHER -> BASHER
                VehicleType.DRIFT -> DRIFT
            }
        }
        
        /**
         * All presets
         */
        fun allPresets(): List<PresetTune> = listOf(CRAWLER, BASHER, DRIFT)
    }
}