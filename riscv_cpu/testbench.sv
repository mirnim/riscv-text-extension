module testbench();
    logic clk, rst;
    logic [31:0] counter;
    initial begin
        clk = 1'b0;
        counter = 0;
        forever #5 begin 
            clk = ~clk;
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
        counter++;
        if ((counter % 500 == 0)||(risc_v.main_memory.mem[8191] == 1)) begin
            $display(
                "x1=%d #8191 = %d counter = %d",
                risc_v.reg_file.registers[1],
                risc_v.main_memory.mem[8191],
                counter
            );
        end
        if (risc_v.main_memory.mem[8191] == 1) $finish;
    end
    initial begin
        #2000000;
        $finish;
    end
endmodule
