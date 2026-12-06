import Foundation

// MARK: - ESCape32 Parameter Catalog
//
// Ground truth: verbatim transcription of CFG_MAP from
// neoxic/ESCape32 src/prog.c (firmware rev 17). Format per entry:
// XX(idx, type, key, label, options, decimals, min, max, step, requiresBrushed, sideEffect)
//   type: val = integer (dec < 0 means enum-by-index), str = free text
//   options: semicolon-separated display labels for enums (val with dec < 0)
//   decimals: val with dec > 0 are printed with that many decimal places (e.g. Volt = 2 dec)
//   requiresBrushed: param only applies when brushed mode is on
//   sideEffect: rearm (throt_mode, input_mode) or none

struct ESCParameter: Equatable, Identifiable, Hashable {
    enum Kind: Equatable, Hashable {
        case boolean            // off/on toggle (options "off;on")
        case enumeration([String]) // options list, value is index
        case integer(min: Int, max: Int, step: Int, unit: String)
        case decimal(min: Double, max: Double, step: Double, unit: String)
        case text(maxLength: Int)
    }

    let id: String          // param name, e.g. "throt_set"
    let label: String       // human label, e.g. "Throttle Setpoint"
    let category: Category
    let kind: Kind
    let explanation: String // what it does, in plain words
    let warning: String?    // safety note when relevant
    let requiresBrushed: Bool
    let rearms: Bool        // changing it rearms the ESC

    init(id: String, label: String, category: Category, kind: Kind, explanation: String,
         warning: String? = nil, requiresBrushed: Bool = false, rearms: Bool = false) {
        self.id = id
        self.label = label
        self.category = category
        self.kind = kind
        self.explanation = explanation
        self.warning = warning
        self.requiresBrushed = requiresBrushed
        self.rearms = rearms
    }

    enum Category: String, CaseIterable, Equatable {
        case basic = "Basics"
        case throttle = "Throttle & Input"
        case motor = "Motor & Timing"
        case protection = "Protection"
        case telemetry = "Telemetry"
        case audio = "Audio"
        case advanced = "Advanced"
    }

    var isEnum: Bool { if case .enumeration = kind { return true }; return false }
    var isBoolean: Bool { if case .boolean = kind { return true }; return false }
    var isText: Bool { if case .text = kind { return true }; return false }

    /// Candidate values for this parameter, as wire-format strings.
    /// Enums yield indices "0"..."n-1"; everything else yields the current value only.
    var candidateValues: [String] {
        switch kind {
        case .boolean: return ["0", "1"]
        case .enumeration(let options): return Array(0..<options.count).map { String($0) }
        default: return []
        }
    }

    /// Human-readable label for a wire value.
    func displayValue(_ value: String) -> String {
        switch kind {
        case .boolean:
            return value == "0" ? "Off" : "On"
        case .enumeration(let options):
            guard let idx = Int(value), idx >= 0, idx < options.count else { return value }
            return options[idx]
        case .integer(let min, let max, let step, let unit):
            return "\(value)\(unit.isEmpty ? "" : " \(unit)")  (\(min)–\(max)\(unit.isEmpty ? "" : " \(unit)"), step \(step))"
        case .decimal(let min, let max, let step, let unit):
            return "\(value)\(unit.isEmpty ? "" : " \(unit)")  (\(min)–\(max)\(unit.isEmpty ? "" : " \(unit)"), step \(step))"
        case .text:
            return value
        }
    }

    /// Validate a wire value against this parameter's kind.
    func validate(_ value: String) -> String? {
        switch kind {
        case .boolean:
            return value == "0" || value == "1" ? nil : "Must be 0 (off) or 1 (on)."
        case .enumeration(let options):
            guard let idx = Int(value), idx >= 0, idx < options.count else {
                return "Must be an option from 0 to \(options.count - 1)."
            }
            return nil
        case .integer(let min, let max, let step, _):
            guard let num = Int(value) else { return "Must be a whole number." }
            guard num >= min && num <= max else { return "Out of range: \(min)–\(max)." }
            if step > 0, num % step != 0 { return "Must be a multiple of \(step)." }
            return nil
        case .decimal(let min, let max, _, _):
            guard let num = Double(value) else { return "Must be a number." }
            guard num >= min && num <= max else { return "Out of range: \(min)–\(max)." }
            return nil
        case .text(let maxLength):
            guard value.count <= maxLength else { return "Too long (max \(maxLength) characters)." }
            return value.isEmpty ? nil : nil
        }
    }
}

// MARK: - The catalog (verbatim CFG_MAP from prog.c rev 17)

enum ESCParameterCatalog {

    static let all: [ESCParameter] = [
        // --- Basics ---
        ESCParameter(id: "arm", label: "Arm", category: .basic,
                     kind: .boolean,
                     explanation: "Arms or disarms the ESC. When armed, the ESC responds to throttle input. Always disarm before handling the vehicle.",
                     warning: "Arming may cause the motor to spin if throttle is applied.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "damp", label: "Damping", category: .basic,
                     kind: .boolean,
                     explanation: "Smooths motor operation to reduce oscillation and noise. Useful for direct-drive and high-pole-count motors.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "revdir", label: "Reverse Direction", category: .basic,
                     kind: .boolean,
                     explanation: "Reverses motor direction. Flip this if the motor spins the wrong way.",
                     warning: "Test with wheels off the ground first.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "brushed", label: "Brushed Mode", category: .basic,
                     kind: .boolean,
                     explanation: "Switches between brushless (off) and brushed (on) motor control. Most ESCape32 builds are brushless.",
                     requiresBrushed: false, rearms: false),

        // --- Throttle & Input ---
        ESCParameter(id: "throt_mode", label: "Throttle Mode", category: .throttle,
                     kind: .enumeration(["Forward", "Forward/Reverse", "Forward/Brake/Reverse", "Forward/Brake"]),
                     explanation: "Controls what the throttle channel does: forward only, or with reverse, braking, and brake-at-neutral behavior.",
                     warning: "Changing this rearms the ESC.",
                     requiresBrushed: false, rearms: true),
        ESCParameter(id: "throt_rev", label: "Reverse Power", category: .throttle,
                     kind: .enumeration(["100%", "75%", "50%", "25%"]),
                     explanation: "Limits how much power is delivered in reverse. Lower values are safer for beginners.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "throt_brk", label: "Brake Power", category: .throttle,
                     kind: .integer(min: 0, max: 100, step: 0, unit: "%"),
                     explanation: "How much braking force is applied when the throttle is in the brake zone.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "throt_set", label: "Throttle Setpoint", category: .throttle,
                     kind: .integer(min: 0, max: 100, step: 0, unit: "%"),
                     explanation: "Maximum throttle output. Lower this to limit top speed without changing the motor.",
                     warning: "Only adjustable when disarmed.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "throt_ztc", label: "Zero Throttle Cutoff", category: .throttle,
                     kind: .boolean,
                     explanation: "Cuts output completely at zero throttle instead of allowing cogging drag. Cleaner idle, slightly less smooth spin-up.",
                     requiresBrushed: true, rearms: false),
        ESCParameter(id: "throt_cal", label: "Throttle Calibration", category: .throttle,
                     kind: .boolean,
                     explanation: "Enables calibration mode to teach the ESC your transmitter's throttle endpoints. Follow the calibration prompts.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "throt_min", label: "Throttle Min", category: .throttle,
                     kind: .integer(min: 900, max: 1900, step: 10, unit: "µs"),
                     explanation: "Pulse width interpreted as full throttle-off. Usually 1100 µs.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "throt_mid", label: "Throttle Mid", category: .throttle,
                     kind: .integer(min: 1000, max: 2000, step: 10, unit: "µs"),
                     explanation: "Pulse width interpreted as neutral throttle. Usually 1500 µs.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "throt_max", label: "Throttle Max", category: .throttle,
                     kind: .integer(min: 1100, max: 2100, step: 10, unit: "µs"),
                     explanation: "Pulse width interpreted as full throttle. Usually 1900 µs.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "analog_min", label: "Analog Input Min", category: .throttle,
                     kind: .integer(min: 0, max: 3200, step: 10, unit: "mV"),
                     explanation: "Analog input voltage read as zero throttle (analog input mode only).",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "analog_max", label: "Analog Input Max", category: .throttle,
                     kind: .integer(min: 200, max: 3400, step: 10, unit: "mV"),
                     explanation: "Analog input voltage read as full throttle (analog input mode only).",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "input_mode", label: "Input Mode", category: .throttle,
                     kind: .enumeration(["Servo", "Analog", "Serial", "iBUS", "SBUS", "CRSF", "EXBUS", "HoTT"]),
                     explanation: "Where throttle commands come from: receiver channels (servo/analog/serial) or a serial protocol (iBUS, SBUS, CRSF, EXBUS, HoTT).",
                     warning: "Changing this rearms the ESC. Match it to your receiver/FC.",
                     requiresBrushed: false, rearms: true),
        ESCParameter(id: "input_ch1", label: "Input Channel 1", category: .throttle,
                     kind: .integer(min: 0, max: 32, step: 0, unit: ""),
                     explanation: "Which receiver channel feeds throttle (channel mapping).",
                     requiresBrushed: false, rearms: true),
        ESCParameter(id: "input_ch2", label: "Input Channel 2", category: .throttle,
                     kind: .integer(min: 0, max: 32, step: 0, unit: ""),
                     explanation: "Which receiver channel feeds the second input (e.g. steering or aux).",
                     requiresBrushed: false, rearms: false),

        // --- Motor & Timing ---
        ESCParameter(id: "timing", label: "Timing Advance", category: .motor,
                     kind: .integer(min: 1, max: 31, step: 0, unit: ""),
                     explanation: "Ignition timing advance. Higher values add top-end power but draw more current and heat. Start at default and adjust in small steps.",
                     warning: "Too much timing can overheat motors and ESCs.",
                     requiresBrushed: true, rearms: false),
        ESCParameter(id: "sine_range", label: "Sine Range", category: .motor,
                     kind: .integer(min: 0, max: 25, step: 0, unit: "%"),
                     explanation: "Portion of the throttle range using smooth sine-wave commutation instead of trapezoidal. Lower = smoother at low speed.",
                     requiresBrushed: true, rearms: false),
        ESCParameter(id: "sine_power", label: "Sine Power", category: .motor,
                     kind: .integer(min: 1, max: 15, step: 0, unit: "%"),
                     explanation: "Strength of the sine-wave commutation curve. Higher = more organic feel, slightly less efficient.",
                     requiresBrushed: true, rearms: false),
        ESCParameter(id: "freq_min", label: "Min Commutation Freq", category: .motor,
                     kind: .integer(min: 16, max: 48, step: 0, unit: "kHz"),
                     explanation: "Minimum commutation frequency. Lower values allow slower, smoother motor speeds at the cost of some efficiency.",
                     requiresBrushed: true, rearms: false),
        ESCParameter(id: "freq_max", label: "Max Commutation Freq", category: .motor,
                     kind: .integer(min: 16, max: 96, step: 0, unit: "kHz"),
                     explanation: "Maximum commutation frequency. Higher values suit high-KV motors; lower values run cooler.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "duty_min", label: "Min Duty", category: .motor,
                     kind: .integer(min: 1, max: 100, step: 0, unit: "%"),
                     explanation: "Minimum duty cycle floor. Raises the low-speed power floor.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "duty_max", label: "Max Duty", category: .motor,
                     kind: .integer(min: 1, max: 100, step: 0, unit: "%"),
                     explanation: "Maximum duty cycle ceiling. Caps power delivery to protect the motor.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "duty_spup", label: "Startup Duty", category: .motor,
                     kind: .integer(min: 1, max: 100, step: 0, unit: "%"),
                     explanation: "Duty cycle used during spin-up. Higher values launch harder but stress the drivetrain.",
                     requiresBrushed: true, rearms: false),
        ESCParameter(id: "duty_ramp", label: "Duty Ramp", category: .motor,
                     kind: .integer(min: 0, max: 100, step: 0, unit: "kERPM"),
                     explanation: "How fast duty cycle ramps during acceleration (per 1000 ERPM). Lower = gentler acceleration.",
                     requiresBrushed: true, rearms: false),
        ESCParameter(id: "duty_rate", label: "Duty Rate", category: .motor,
                     kind: .integer(min: 1, max: 100, step: 1, unit: "%/ms"),
                     explanation: "Duty cycle change rate limit. Acts as a slew-rate limiter for sudden throttle inputs.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "duty_drag", label: "Drag Brake", category: .motor,
                     kind: .integer(min: 0, max: 100, step: 0, unit: "%"),
                     explanation: "Applies drag braking when throttle is released, slowing the motor faster.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "duty_lock", label: "Duty Lock", category: .motor,
                     kind: .enumeration(["Off", "Soft", "Hard"]),
                     explanation: "Locks the duty cycle at zero throttle to hold position (soft) or resist rotation (hard). Useful for crawlers.",
                     requiresBrushed: true, rearms: false),

        // --- Protection ---
        ESCParameter(id: "prot_stall", label: "Stall Protection", category: .protection,
                     kind: .integer(min: 0, max: 3500, step: 10, unit: "ERPM"),
                     explanation: "ERPM threshold below which a stall is detected and power is cut. 0 disables.",
                     warning: "Critical safety feature. Keep enabled for driving.",
                     requiresBrushed: true, rearms: false),
        ESCParameter(id: "prot_temp", label: "Temperature Limit", category: .protection,
                     kind: .integer(min: 0, max: 140, step: 5, unit: "°C"),
                     explanation: "ESC temperature at which protection kicks in and power is reduced. 0 disables.",
                     warning: "Critical safety feature. Set below your ESC's rated max.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "prot_sens", label: "Protection Sensor", category: .protection,
                     kind: .enumeration(["ESC", "Motor", "Both"]),
                     explanation: "Which temperature sensor triggers protection: ESC only, motor (external sensor), or both.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "prot_volt", label: "Voltage Cutoff", category: .protection,
                     kind: .decimal(min: 0, max: 38, step: 1, unit: "V"),
                     explanation: "Per-cell voltage cutoff for LiPo protection. Typical: 3.2V–3.5V per cell. 0 disables.",
                     warning: "Protects your battery from over-discharge. Recommended for LiPo.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "prot_cells", label: "Cell Count", category: .protection,
                     kind: .integer(min: 0, max: 24, step: 0, unit: ""),
                     explanation: "Number of battery cells. Used for voltage cutoff math and warnings. 0 = auto/disabled.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "prot_curr", label: "Current Limit", category: .protection,
                     kind: .integer(min: 0, max: 999, step: 0, unit: "A"),
                     explanation: "Maximum current before protection engages. 0 disables.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "prot_park", label: "Park Behavior", category: .protection,
                     kind: .integer(min: 0, max: 4, step: 0, unit: ""),
                     explanation: "What the ESC does when protection triggers (cut, limit, brake, etc.).",
                     requiresBrushed: false, rearms: false),

        // --- Telemetry ---
        ESCParameter(id: "telem_mode", label: "Telemetry Protocol", category: .telemetry,
                     kind: .enumeration(["KISS", "KISS auto", "iBUS", "S.Port", "CRSF", "MSB", "HoTT"]),
                     explanation: "Telemetry protocol sent to your flight controller or receiver. Match this to your system (e.g. CRSF for EdgeTX/TBS, iBUS for FlySky).",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "telem_phid", label: "Telemetry Port ID", category: .telemetry,
                     kind: .integer(min: 0, max: 28, step: 0, unit: ""),
                     explanation: "Port ID used by some telemetry protocols (CRSF/HoTT sensor discovery).",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "telem_poles", label: "Telemetry Pole Count", category: .telemetry,
                     kind: .integer(min: 2, max: 100, step: 0, unit: ""),
                     explanation: "Motor pole count used to convert ERPM to RPM for telemetry reports.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "telem_volt", label: "Telemetry Voltage Scale", category: .telemetry,
                     kind: .decimal(min: -80, max: 160, step: 0, unit: ""),
                     explanation: "Voltage reporting calibration offset/scale for telemetry.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "telem_curr", label: "Telemetry Current Scale", category: .telemetry,
                     kind: .decimal(min: -100, max: 200, step: 0, unit: ""),
                     explanation: "Current reporting calibration offset/scale for telemetry.",
                     requiresBrushed: false, rearms: false),

        // --- Audio ---
        ESCParameter(id: "music", label: "Boot Music", category: .audio,
                     kind: .text(maxLength: 255),
                     explanation: "RTTTL ringtone string played on boot. Format: name:d=duration,o=octave,b=bpm|notes",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "volume", label: "Volume", category: .audio,
                     kind: .integer(min: 0, max: 100, step: 0, unit: "%"),
                     explanation: "Beeper/music volume. 0 mutes the ESC.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "beacon", label: "Beacon", category: .audio,
                     kind: .integer(min: 0, max: 100, step: 0, unit: "%"),
                     explanation: "Beacon tone volume for locating the vehicle. 0 disables.",
                     requiresBrushed: false, rearms: false),

        // --- Advanced ---
        ESCParameter(id: "bec", label: "BEC Voltage", category: .advanced,
                     kind: .enumeration(["5.5V", "6.5V", "7.4V", "8.4V", "12V"]),
                     explanation: "BEC output voltage for receiver/servos. Match your receiver and servos' ratings. 12V for high-voltage servos only.",
                     warning: "Wrong BEC voltage can damage receivers and servos.",
                     requiresBrushed: false, rearms: false),
        ESCParameter(id: "led", label: "LED Mask", category: .advanced,
                     kind: .integer(min: 0, max: 15, step: 0, unit: ""),
                     explanation: "Bitmask controlling which LED indicators are active (4 bits).",
                     requiresBrushed: false, rearms: false),
    ]

    static func parameter(named name: String) -> ESCParameter? {
        all.first { $0.id == name }
    }

    /// Parameters relevant to a given brushed-mode setting (mirrors firmware exp1 gates).
    static func visibleParameters(brushed: Bool) -> [ESCParameter] {
        all.filter { !$0.requiresBrushed || brushed }
    }
}