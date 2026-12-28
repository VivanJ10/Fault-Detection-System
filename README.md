# Fault-Detection-System
This is a multi-sensor monitoring system on an Artix-7 FPGA, written in VHDL and Verilog. It reads temperature from a DHT11 and X-axis acceleration from an MPU6050, and takes a simulated current value from DIP switches. It shows temperature and acceleration on a 7-segment display and sends all three values to a PC over UART once per second. 
