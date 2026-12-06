# WiFi Linker API Quick Reference

## Connection

```
WebSocket: ws://192.168.4.1/ws
WiFi AP: ESCape32-WiFi-Link (open network)
```

## Basic Commands

### Read Parameter
```
Request:  get arm
Response: get arm: 0
          OK
```

### Write Parameter
```
Request:  set arm 1
Response: set arm 1
          OK
```

### List All Parameters
```
Request:  show
Response: arm: 0
          throt_set: 0
          damp: 0
          ...
          show
          OK
```

### Save Configuration
```
Request:  save
Response: save
          OK
```

### Reset Configuration
```
Request:  reset
Response: reset
          OK
```

### Get Firmware Info
```
Request:  info
Response: ESCape32 v16.1
          Target: STM32F072
          info
          OK
```

## Advanced Commands

### Probe Connection
```
Request:  _probe
Response: _probe
          OK
```

### Set Write Protect
```
Request:  _setwrp 0x33
Response: _setwrp
          OK
```

## Parameter Types

### Boolean Parameters
- `arm` - Arm/disarm ESC
- `damp` - Damping mode
- `revdir` - Reverse direction
- `brushed` - Brushed motor mode
- `throt_ztc` - Zero throttle cutoff
- `throt_cal` - Throttle calibration

### Enum Parameters
- `duty_lock` - Duty cycle lock
- `throt_mode` - Throttle mode (0-7)
- `throt_rev` - Throttle reverse (0-3: 100%, 75%, 50%, 25%)
- `input_mode` - Input source (0-7: RX, iBUS, SBUS, CRSF, EXBUS, HoTT)
- `telem_mode` - Telemetry protocol (0-6: KISS, KISS auto, iBUS, S.Port, CRSF, MSB, HoTT)
- `prot_sens` - Protection sensitivity
- `bec` - BEC voltage (0-4: 5.5V, 6.5V, 7.4V, 8.4V, 12V)

### String Parameters
- `music` - RTTTL music string
- `volume` - Volume level (0-100)

### Numeric Parameters
- `throt_set` - Throttle set value
- `timing` - Motor timing
- `sine_range` - Sine wave range
- `sine_power` - Sine power
- `freq_min` - Minimum frequency
- `duty_spup` - Duty startup
- `duty_ramp` - Duty ramp

## Response Format

All responses follow this pattern:
```
<command> [data lines...]
<command>
OK
```

Or on error:
```
<command> [data lines...]
<command>
ERROR
```

## Implementation Notes

1. **All messages must end with `\n`** (newline)
2. **Parameters are case-sensitive**
3. **Values are strings** (even numeric ones)
4. **Unknown parameters are ignored**
5. **Invalid values may be clamped by ESC**
6. **Connection is persistent** - keep WebSocket open
7. **Reconnect on failure** - connection may drop

## Example Session

```javascript
// Connect
const ws = new WebSocket('ws://192.168.4.1/ws');

ws.onopen = () => {
    // Get all parameters
    ws.send('show\n');
    
    // Set throttle mode
    ws.send('set throt_mode 2\n');
    
    // Save configuration
    ws.send('save\n');
};

ws.onmessage = (event) => {
    console.log('Received:', event.data);
    
    // Parse response
    const lines = event.data.split('\n').filter(l => l.trim());
    const command = lines[0].split(' ')[0];
    const status = lines[lines.length - 1];
    
    if (status === 'OK') {
        console.log('Success!');
    } else {
        console.error('Error!');
    }
};
```

## Troubleshooting

### Connection Fails
- Check WiFi is connected to `ESCape32-WiFi-Link`
- Verify IP is `192.168.4.1`
- Check ESP32 is powered and LED is on

### Parameter Not Found
- Parameter names are case-sensitive
- Check spelling matches firmware exactly
- Some parameters may not exist on all firmware versions

### Write Fails
- Check value is in valid range
- Some parameters require ESC to be disarmed
- Try `reset` then `save` first

### Connection Drops
- ESC may power off
- WiFi may disconnect
- Implement reconnection logic

## Resources

- **Firmware Source:** https://github.com/neoxic/ESCape32-WiFi-Link
- **ESCape32 ESC:** https://github.com/neoxic/ESCape32
- **Wiki:** https://github.com/neoxic/ESCape32/wiki/WiFiLink