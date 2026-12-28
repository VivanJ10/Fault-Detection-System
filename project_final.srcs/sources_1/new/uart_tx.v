module uart_tx #(
    parameter clk_freq = 50_000_000,
    parameter baud     = 115200
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] tx_data,
    input  wire       tx_start,
    output reg        tx,
    output reg        tx_busy
);

localparam integer CLKS_PER_BIT = clk_freq / baud;

reg [15:0] baud_cnt;
reg [3:0]  bit_idx;
reg [9:0]  shift_reg;

always @(posedge clk) begin
    if (!rst_n) begin
        tx        <= 1'b1;
        tx_busy   <= 1'b0;
        baud_cnt  <= 0;
        bit_idx   <= 0;
        shift_reg <= 10'h3FF;
    end
    else begin
        if (tx_start && !tx_busy) begin
            shift_reg <= {1'b1, tx_data, 1'b0};
            tx_busy   <= 1'b1;
            baud_cnt  <= 0;
            bit_idx   <= 0;
            tx <= 1'b0; 
        end
        else if (tx_busy) begin
            if (baud_cnt == CLKS_PER_BIT-1) begin
                baud_cnt <= 0;
                bit_idx <= bit_idx + 1;
                if (bit_idx == 9) begin
                    tx_busy <= 1'b0;
                    tx      <= 1'b1;
                end
                else begin
                    tx <= shift_reg[1];
                    shift_reg <= {1'b1, shift_reg[9:1]};
                end
            end
            else begin
                baud_cnt <= baud_cnt + 1;
            end
        end
    end
end
endmodule
