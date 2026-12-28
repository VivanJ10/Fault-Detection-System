## Onboard 50 MHz Clock Input
set_property PACKAGE_PIN N11 [get_ports clk]
set_property IOSTANDARD LVCMOS33 [get_ports clk]
create_clock -add -name sys_clk_pin -period 20.000 -waveform {0 10} [get_ports clk]

## Push Buttons: Reset (SW19) & Enter (SW20)
set_property PACKAGE_PIN M12 [get_ports rst]
set_property IOSTANDARD LVCMOS33 [get_ports rst]

set_property PACKAGE_PIN L13 [get_ports enter_btn]
set_property IOSTANDARD LVCMOS33 [get_ports enter_btn]

## Slide Switches: DHT Trigger (SW18) & MPU Trigger (SW17)
set_property PACKAGE_PIN M6 [get_ports sw_dht_trig]
set_property IOSTANDARD LVCMOS33 [get_ports sw_dht_trig]

set_property PACKAGE_PIN M5 [get_ports sw_mpu_trig]
set_property IOSTANDARD LVCMOS33 [get_ports sw_mpu_trig]

## 8 DIP Switches for Manual Current Bus (SW7 - SW14)
set_property PACKAGE_PIN M1 [get_ports {data_in[0]}]
set_property PACKAGE_PIN N3 [get_ports {data_in[1]}]
set_property PACKAGE_PIN N2 [get_ports {data_in[2]}]
set_property PACKAGE_PIN N1 [get_ports {data_in[3]}]
set_property PACKAGE_PIN P1 [get_ports {data_in[4]}]
set_property PACKAGE_PIN P4 [get_ports {data_in[5]}]
set_property PACKAGE_PIN T8 [get_ports {data_in[6]}]
set_property PACKAGE_PIN T7 [get_ports {data_in[7]}]
set_property IOSTANDARD LVCMOS33 [get_ports {data_in[*]}]

## 1-Wire DHT11 Pin (Header J11 Pin 15)
set_property PACKAGE_PIN N14 [get_ports dht11_data]
set_property IOSTANDARD LVCMOS33 [get_ports dht11_data]
set_property PULLUP true [get_ports dht11_data]

## I2C Master Pins for MPU6050 (Header J11 Pins 7 & 9)
set_property PACKAGE_PIN P15 [get_ports mpu_scl]
set_property IOSTANDARD LVCMOS33 [get_ports mpu_scl]
set_property PULLUP true [get_ports mpu_scl]

set_property PACKAGE_PIN R15 [get_ports mpu_sda]
set_property IOSTANDARD LVCMOS33 [get_ports mpu_sda]
set_property PULLUP true [get_ports mpu_sda]

## UART Transmit
set_property PACKAGE_PIN C4 [get_ports uart_tx_out]
set_property IOSTANDARD LVCMOS33 [get_ports uart_tx_out]

## 4-Digit 7-Segment Display Anodes
set_property PACKAGE_PIN G4 [get_ports {anode[3]}]
set_property PACKAGE_PIN G5 [get_ports {anode[2]}]
set_property PACKAGE_PIN E1 [get_ports {anode[1]}]
set_property PACKAGE_PIN F2 [get_ports {anode[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {anode[*]}]

## 7-Segment Display Segments A-G & DP
set_property PACKAGE_PIN G2 [get_ports {seg[0]}]
set_property PACKAGE_PIN G1 [get_ports {seg[1]}]
set_property PACKAGE_PIN H5 [get_ports {seg[2]}]
set_property PACKAGE_PIN H4 [get_ports {seg[3]}]
set_property PACKAGE_PIN J5 [get_ports {seg[4]}]
set_property PACKAGE_PIN J4 [get_ports {seg[5]}]
set_property PACKAGE_PIN H2 [get_ports {seg[6]}]
set_property PACKAGE_PIN H1 [get_ports dp]
set_property IOSTANDARD LVCMOS33 [get_ports {seg[*]}]
set_property IOSTANDARD LVCMOS33 [get_ports dp]

## Status LED Indicator (LED D3)
set_property PACKAGE_PIN J3 [get_ports ready_led]
set_property IOSTANDARD LVCMOS33 [get_ports ready_led]