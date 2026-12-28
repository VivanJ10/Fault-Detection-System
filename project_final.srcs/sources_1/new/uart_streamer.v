`timescale 1ns / 1ps

module uart_streamer #(
    parameter integer clk_freq   = 50_000_000,
    parameter integer baud_rate  = 115200,
    parameter integer sample_div = 50_000_000 
)(
    input  wire         clk,
    input  wire         rst_n,
    input  wire [7:0]   dht11_temp,
    input  wire [7:0]   mpu6050_accel,
    input  wire [7:0]   manual_current,
    output reg  [7:0]   tx_data,
    output reg          tx_start,
    input  wire         tx_busy
);

    function [7:0] hex2ascii;
        input [3:0] hex_nibble;
        begin
            if (hex_nibble < 4'hA)
                hex2ascii = 8'h30 + hex_nibble; 
            else
                hex2ascii = 8'h37 + hex_nibble; 
        end
    endfunction

    reg [31:0] div_cnt;
    wire sample_tick;

    assign sample_tick = (div_cnt == sample_div - 1);

    always @(posedge clk) begin
        if (!rst_n) begin
            div_cnt <= 32'd0;
        end else if (sample_tick) begin
            div_cnt <= 32'd0;
        end else begin
            div_cnt <= div_cnt + 1'b1;
        end
    end

    reg [127:0] stream_shift;
    reg [4:0]   byte_count;
    reg [1:0]   state;

    localparam [1:0] IDLE           = 2'd0;
    localparam [1:0] SEND_DATA      = 2'd1;
    localparam [1:0] WAIT_DATA_HIGH = 2'd2;
    localparam [1:0] WAIT_DATA_LOW  = 2'd3;

    always @(posedge clk) begin
        if (!rst_n) begin
            state        <= IDLE;
            tx_data      <= 8'h00;
            tx_start     <= 1'b0;
            stream_shift <= 128'd0;
            byte_count   <= 5'd0;
        end else begin
            tx_start <= 1'b0;

            case (state)
                IDLE: begin
                    if (sample_tick) begin
                        stream_shift <= {
                            8'h54, 8'h3A, hex2ascii(dht11_temp[7:4]), hex2ascii(dht11_temp[3:0]), 8'h20,      
                            8'h41, 8'h3A, hex2ascii(mpu6050_accel[7:4]), hex2ascii(mpu6050_accel[3:0]), 8'h20, 
                            8'h43, 8'h3A, hex2ascii(manual_current[7:4]), hex2ascii(manual_current[3:0]),     
                            8'h0D, 8'h0A                                                                      
                        };
                        byte_count <= 5'd0;
                        state      <= SEND_DATA;
                    end
                end
                SEND_DATA: begin
                    if (!tx_busy) begin
                        tx_data  <= stream_shift[127:120];
                        tx_start <= 1'b1;
                        stream_shift <= { stream_shift[119:0], 8'h00 };
                        byte_count <= byte_count + 1'b1;
                        state      <= WAIT_DATA_HIGH;
                    end
                end
                WAIT_DATA_HIGH: begin
                    if (tx_busy) state <= WAIT_DATA_LOW;
                end
                WAIT_DATA_LOW: begin
                    if (!tx_busy) begin
                        if (byte_count == 5'd16) state <= IDLE;
                        else state <= SEND_DATA;
                    end
                end
                default: begin
                    state      <= IDLE;
                    byte_count <= 5'd0;
                end
            endcase
        end
    end
endmodule