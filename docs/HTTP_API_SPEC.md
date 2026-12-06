# ESC Tuner - HTTP API Specification

Based on reverse-engineering the WiFi Linker firmware (ESCape32-WiFi-Link).

## Connection

- **Protocol:** WebSocket
- **Endpoint:** `ws://192.168.4.1/ws` (default AP mode IP)
- **AP SSID:** `ESCape32-WiFi-Link`
- **DNS:** Linker resolves `escape32.org` to `192.168.4.1` via embedded DNS server

## Message Format

Commands are sent as newline-terminated text messages. Responses follow the same format.

### Command Pattern
```
<command> [args]\n
```

### Response Pattern
```
<command> [data]\n
OK\n
```
or
```
<command> [data]\n
ERROR\n
```

## Core Commands

### Parameter Operations

#### GET Parameter
**Request:** `get <param_name>\n`
**Response:** `get <param_name>: <value>\nOK\n`

Example:
```
Request: get arm\n
Response: get arm: 0\nOK\n
```

#### SET Parameter
**Request:** `set <param_name> <value>\n`
**Response:** `set <param_name> <value>\nOK\n`

Example:
```
Request: set arm 1\n
Response: set arm 1\nOK\n
```

#### SHOW All Parameters
**Request:** `show\n`
**Response:** Multiple lines of `<param_name>: <value>\n` followed by `show\nOK\n`

Example:
```
Request: show\n
Response: 
arm: 0\n
throt_set: 0\n
...
show\n
OK\n
```

### Configuration Operations

#### SAVE Configuration
**Request:** `save\n`
**Response:** `save\nOK\n`

Example:
```
Request: save\n
Response: save\nOK\n
```

#### RESET Configuration
**Request:** `reset\n`
**Response:** `reset\nOK\n`

Example:
```
Request: reset\n
Response: reset\nOK\n
```

### Info Commands

#### GET INFO
**Request:** `info\n`
**Response:** Multi-line firmware info followed by `info\nOK\n`

Example:
```
Request: info\n
Response:
ESCape32 v16.1\n
Target: [STM32F072]\n
info\n
OK\n
```

### Internal Commands (for advanced use)

#### PROBE
**Request:** `_probe\n`
**Response:** `_probe\nOK\n` or `_probe\nERROR\n`

#### INFO (internal)
**Request:** `_info\n`
**Response:** Returns hex-encoded firmware info

#### SETWRP
**Request:** `_setwrp <value>\n`
**Response:** `_setwrp\nOK\n` or `_setwrp\nERROR\n`

#### UPDATE
**Request:** `_update <size> <boot> <wrp>\n`
**Response:** Progress updates and completion status

## Known Parameters

Based on the web UI source, these parameters are recognized:

### Boolean Parameters
- `arm` - Arm/disarm ESC
- `damp` - Damping mode
- `revdir` - Reverse direction
- `brushed` - Brushed motor mode
- `throt_ztc` - Zero throttle cutoff
- `throt_cal` - Throttle calibration

### Enum Parameters
- `duty_lock` - Duty cycle lock options
- `throt_mode` - Throttle mode (I00-I07)
- `throt_rev` - Throttle reverse percentage (100%, 75%, 50%, 25%)
- `input_mode` - Input source (RX, iBUS, SBUS, CRSF, EXBUS, HoTT)
- `telem_mode` - Telemetry protocol (KISS, KISS auto, iBUS, S.Port, CRSF, MSB, HoTT)
- `prot_sens` - Protection sensitivity
- `bec` - BEC voltage (5.5V, 6.5V, 7.4V, 8.4V, 12V)

### String Parameters
- `music` - RTTTL music string
- `volume` - Volume level

### Bitfield Parameters
- `led` - LED configuration (4 bits)

### Numeric Parameters
- `throt_set` - Throttle set value
- `timing` - Motor timing
- `sine_range` - Sine wave range
- `sine_power` - Sine power
- `freq_min` - Minimum frequency
- `duty_spup` - Duty startup
- `duty_ramp` - Duty ramp

## WebSocket Lifecycle

1. Connect to `ws://192.168.4.1/ws`
2. Send commands as newline-terminated text
3. Receive responses (may be multiple lines per command)
4. Disconnect when done

## Error Handling

- Commands return `ERROR\n` on failure
- Unknown parameters are ignored
- Invalid values may be clamped by ESC firmware
- Connection loss requires reconnection

## Notes

- All parameters are case-sensitive
- Values are typically strings (even numeric ones)
- The `show` command returns ALL known parameters
- Parameter values persist to ESC flash with `save` command
- Firmware version affects available parameters