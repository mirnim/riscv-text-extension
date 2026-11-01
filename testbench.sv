module testbench();
    logic clk, rst;
    logic [31:0] counter;
    initial begin
        clk = 1'b0;
        counter = 0;
        forever #5 begin 
            clk = ~clk;
            counter++;
        end
    end
    initial begin
        rst = 1'b1;
        #20 rst = 1'b0;
    end

    initial begin
        $dumpfile("testbench.vcd");
        $dumpvars(0, testbench);
    end
    
    core risc_v(.clk(clk), .rst(rst));
    
    always @(posedge clk) begin
        $display(
            "x1=%d #1024 = %d #893 = %d #3572 = %d counter = %d",
            risc_v.reg_file.registers[1],
            risc_v.data_mem.mem[1024],
            risc_v.data_mem.mem[893],
            risc_v.data_mem.mem[3572],
            counter
        );
        if (risc_v.data_mem.mem[1024] == 1) $finish;
    end
    initial begin
        #200000;
        $finish;
    end
endmodule
