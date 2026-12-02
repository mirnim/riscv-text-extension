module uart_transmitter import constants::*; (
    input logic clk,
    input logic rst,

    input logic start,
    input logic [7:0] data,

    output logic busy,
    output logic tx
);

    localparam int DIVIDER = UART_CLK_HZ / UART_BAUD;

    logic [$clog2(DIVIDER)-1:0] tick_count;
    logic [3:0] bit_count;
    logic [9:0] shift;

    assign busy = (bit_count != 4'd0);
    assign tx = shift[0];

    always_ff @(posedge clk) begin
        if (rst) begin
            shift <= 10'h3FF;
            bit_count <= 4'd0;
            tick_count <= '0;
        end
        else if (!busy) begin
            if (start) begin
                shift <= {1'b1, data, 1'b0};
                bit_count <= 4'd10;
                tick_count <= ($clog2(DIVIDER))'(DIVIDER - 1);
            end
        end
        else if (tick_count != '0) begin
            tick_count <= tick_count - 1'b1;
        end
        else begin
            shift <= {1'b1, shift[9:1]};
            bit_count <= bit_count - 4'd1;
            tick_count <= ($clog2(DIVIDER))'(DIVIDER - 1);
        end
    end

endmodule
