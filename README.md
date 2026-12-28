# FPGA Multi-Sensor Fault Detection System
 
A real-time sensor monitoring system on a Xilinx Artix-7 FPGA, built as the base for multi-sensor fault detection. It reads temperature from a DHT11, acceleration from an MPU6050 and a manually set "current" value from DIP switches, shows readings on a 7-segment display and streams them to a PC over UART. All logic is written in VHDL and Verilog, with no soft processor.
 
> **Status:** the design acquires, displays and transmits data. Fault thresholds and alarms are not implemented yet, and the MPU6050 interface needs a fix (see [Known limitations](#known-limitations)).
 
## Block diagram
 
![Block diagram of the fault detection system](block_diagram.png)
 
## Features
 
- Custom DHT11 single-wire controller with checksum verification and timeout handling
- Custom I2C master for the MPU6050 (wake-up and X-axis acceleration high byte)
- 8-bit manual input that simulates a current sensor
- Multiplexed 4-digit hexadecimal display
- UART telemetry at 115200 baud, one frame per second
- Continuous sampling with no averaging delay
 
## Hardware
 
| Item | Details |
|---|---|
| FPGA board | EDGE Artix-7 board (XC7A35T, FTG256, speed grade -1) |
| Clock | 50 MHz onboard |
| Sensors | DHT11, MPU6050 |
| Tool | Vivado 2025.2 |
 
## Pin connections
 
| Signal | FPGA pin | Function |
|---|---|---|
| `clk` | N11 | 50 MHz clock |
| `rst` | M12 | Reset button (active high) |
| `data_in[0..7]` | M1, N3, N2, N1, P1, P4, T8, T7 | Manual current value |
| `dht11_data` | N14 | DHT11 data (header J11, pin 15) |
| `mpu_scl`, `mpu_sda` | P15, R15 | I2C (header J11, pins 7 and 9) |
| `uart_tx_out` | C4 | UART transmit |
| `ready_led` | J3 | Heartbeat LED |
| `anode`, `seg`, `dp` | see `pins.xdc` | 7-segment display |
 
`enter_btn` (L13), `sw_dht_trig` (M6) and `sw_mpu_trig` (M5) are assigned but not used by the current logic.
 
## How it works
 
1. After reset, the controller sends the MPU6050 its wake-up command.
2. It reads the DHT11, which has a one-second cooldown between reads.
3. It reads the MPU6050 acceleration register `0x3B`.
4. It toggles the ready LED and returns to step 2.
 
The switch value is sampled while the controller waits for the DHT11.
 
## Output format
 
**Display:** the left two digits show temperature and the right two show acceleration, both in hexadecimal.
 
**UART:** 115200 baud, 8 data bits, no parity, 1 stop bit.
 
```
T:1C A:40 C:0F
```
 
`T` is temperature in °C, `A` is the raw acceleration high byte and `C` is the switch value. All are hexadecimal, so `1C` means 28 °C. The line above is an illustration. `T:FF` indicates a DHT11 timeout. A checksum failure keeps the previous temperature.
 
## Project files
 
| File | Description |
|---|---|
| `fault_detection_system.vhd` | Top module, sensor controllers, control FSM and display |
| `uart_streamer.v` | Builds the ASCII telemetry frame |
| `uart_tx.v` | UART transmitter |
| `pins.xdc` | Pin and clock constraints |
| `fault_detection_system.dcp` | Vivado design checkpoint |
| `block_diagram.png` | Block diagram |
 
## Build and run
 
1. Create a Vivado project for part `xc7a35tftg256-1`.
2. Add the `.vhd` and `.v` files as design sources and `pins.xdc` as a constraint.
3. Set `fault_detection_system` as the top module.
4. Run synthesis and implementation, then generate the bitstream and program the board.
5. Connect the sensors and open a serial terminal with the UART settings above.
 
## Known limitations
 
- **I2C acknowledge cycle:** the write states move from one byte to the next without the ninth (ACK) clock that I2C requires. The MPU6050 is therefore not expected to respond correctly, and `A` should not be trusted until this is fixed.
- **No fault decision logic:** readings are not compared against thresholds.
- Only the high byte of X-axis acceleration is read.
- The current input is simulated with switches.
 
## Future work
 
- Add the I2C ACK/NACK handling
- Add threshold-based fault detection with alarm outputs
- Read all three acceleration axes
- Replace the switches with a real current sensor and ADC
 
## Team
 
- **Vidyut Iyer**, teammate, whose contribution was very important to this project
