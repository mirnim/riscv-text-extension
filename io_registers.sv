module io_registers (
    input logic clk,
    input logic rst,

    input logic write_enable,
    input logic [3:0] address,
    input logic [31:0] write_data,

    output logic [31:0] read_data,
    output logic uart_tx,
    output logic measure
);

    logic [31:0] cycle_count;
    logic uart_busy;

    uart_transmitter transmitter(
        .clk(clk),
        .rst(rst),
        .start(write_enable && (address[3:2] == 2'd0)),
        .data(write_data[7:0]),
        .busy(uart_busy),
        .tx(uart_tx)
    );

    always_ff @(posedge clk) begin
        if (rst) begin
            cycle_count <= 32'b0;
            measure <= 1'b0;
        end
        else begin
            cycle_count <= cycle_count + 32'd1;
            if (write_enable && (address[3:2] == 2'd3)) measure <= write_data[0];
        end
    end

    always_comb begin
        case (address[3:2])
            2'd1: read_data = {31'b0, uart_busy};
            2'd2: read_data = cycle_count;
            2'd3: read_data = {31'b0, measure};
            default: read_data = 32'b0;
        endcase
    end

endmodule
