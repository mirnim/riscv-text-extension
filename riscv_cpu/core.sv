module core import constants::*; (
    input logic clk,
    input logic rst,

    output logic uart_tx,
    output logic measure
);

    // #region IF
    logic stall_pc;
    logic take_branch;
    logic [31:0] branch_target;
    logic [31:0] if_pc_plus_4;
    logic [31:0] if_pc;

    program_counter pc_register(
        .clk(clk),
        .rst(rst),
        .stall(stall_pc),
        .take_branch(take_branch),
        .branch_target(branch_target),
        .pc_plus_4(if_pc_plus_4),
        .pc(if_pc)
    );

    logic [31:0] if_instruction;

    assign if_pc_plus_4 = if_pc + 4;

    // #endregion IF

    // #region IF_ID

    logic stall_if_id;
    logic flush_if_id;
    logic [31:0] id_pc;
    logic [31:0] id_pc_plus_4;
    logic [31:0] id_instruction;

    if_id_reg if_id_register(
        .clk(clk),
        .rst(rst),
        .stall(stall_if_id),
        .flush(flush_if_id),
        .if_pc(if_pc),
        .if_pc_plus_4(if_pc_plus_4),
        .if_instruction(if_instruction),
        .id_pc(id_pc),
        .id_pc_plus_4(id_pc_plus_4),
        .id_instruction(id_instruction)
    );

    // #endregion IF_ID

    // #region ID

    logic id_reg_write;
    load_type_enum id_load_type;
    store_type_enum id_store_type;
    writeback_type_enum id_writeback_type;
    branch_type_enum id_branch_type;
    alu_source1_enum id_alu_source1;
    alu_source2_enum id_alu_source2;
    alu_op_enum id_alu_op;
    logic [4:0] id_rd;
    logic [4:0] id_rs1;
    logic [4:0] id_rs2;

    imm_type_enum imm_type;

    instruction_decode id_module(
        .instruction(id_instruction),
        .reg_write(id_reg_write),
        .load_type(id_load_type),
        .store_type(id_store_type),
        .writeback_type(id_writeback_type),
        .branch_type(id_branch_type),
        .alu_source1(id_alu_source1),
        .alu_source2(id_alu_source2),
        .alu_op(id_alu_op),
        .imm_type(imm_type),
        .rd(id_rd),
        .rs1(id_rs1),
        .rs2(id_rs2)
    );

    logic [31:0] id_imm;
    immediate_generator imm_gen_module(
        .instruction(id_instruction),
        .imm_type(imm_type),
        .imm(id_imm)
    );

    logic [31:0] id_rs1_data;
    logic [31:0] id_rs2_data;

    logic wb_reg_write;
    logic [4:0] wb_rd;
    logic [31:0] wb_write_data;

    register_file reg_file(
        .clk(clk),
        .rs1(id_rs1),
        .rs2(id_rs2),
        .reg_write(wb_reg_write),
        .rd(wb_rd),
        .write_data(wb_write_data),
        .rs1_data(id_rs1_data),
        .rs2_data(id_rs2_data)
    );

    load_type_enum ex_load_type;
    logic [4:0] ex_rd;
    load_type_enum mem_load_type;
    logic [4:0] mem_rd;
    logic hazard_flush_id_ex, flush_id_ex;
    logic div_stall, stall_id_ex, flush_ex_mem;

    hazard_unit hazard(
        .ex_load_type(ex_load_type),
        .ex_rd(ex_rd),
        .id_rs1(id_rs1),
        .id_rs2(id_rs2),
        .div_stall(div_stall),
        .stall_pc(stall_pc),
        .stall_if_id(stall_if_id),
        .flush_id_ex(hazard_flush_id_ex),
        .stall_id_ex(stall_id_ex),
        .flush_ex_mem(flush_ex_mem)
    );

    assign flush_if_id = take_branch;
    assign flush_id_ex = (take_branch || hazard_flush_id_ex);

    // #endregion ID

    // #region ID_EX
    logic [31:0] ex_pc;
    logic [31:0] ex_pc_plus_4;
    logic [31:0] ex_rs1_data;
    logic [31:0] ex_rs2_data;
    logic [31:0] ex_imm;
    logic ex_reg_write;
    store_type_enum ex_store_type;
    writeback_type_enum ex_writeback_type;
    branch_type_enum ex_branch_type;
    alu_source1_enum ex_alu_source1;
    alu_source2_enum ex_alu_source2;
    alu_op_enum ex_alu_op;
    logic [4:0] ex_rs1;
    logic [4:0] ex_rs2;

    id_ex_reg id_ex_register(
        .clk(clk),
        .rst(rst),
        .stall(stall_id_ex),
        .flush(flush_id_ex),
        .id_pc(id_pc),
        .id_pc_plus_4(id_pc_plus_4),
        .id_rs1_data(id_rs1_data),
        .id_rs2_data(id_rs2_data),
        .id_imm(id_imm),
        .id_rd(id_rd),
        .id_rs1(id_rs1),
        .id_rs2(id_rs2),
        .id_reg_write(id_reg_write),
        .id_load_type(id_load_type),
        .id_store_type(id_store_type),
        .id_writeback_type(id_writeback_type),
        .id_branch_type(id_branch_type),
        .id_alu_source1(id_alu_source1),
        .id_alu_source2(id_alu_source2),
        .id_alu_op(id_alu_op),
        .ex_pc(ex_pc),
        .ex_pc_plus_4(ex_pc_plus_4),
        .ex_rs1_data(ex_rs1_data),
        .ex_rs2_data(ex_rs2_data),
        .ex_imm(ex_imm),
        .ex_rd(ex_rd),
        .ex_rs1(ex_rs1),
        .ex_rs2(ex_rs2),
        .ex_reg_write(ex_reg_write),
        .ex_load_type(ex_load_type),
        .ex_store_type(ex_store_type),
        .ex_writeback_type(ex_writeback_type),
        .ex_branch_type(ex_branch_type),
        .ex_alu_source1(ex_alu_source1),
        .ex_alu_source2(ex_alu_source2),
        .ex_alu_op(ex_alu_op)
    );
    // #endregion ID_EX

    // #region EX

    logic mem_reg_write;

    forward_type_enum ex_forward1;
    forward_type_enum ex_forward2;

    forwarding_unit forwarding(
        .ex_rs1(ex_rs1),
        .ex_rs2(ex_rs2),
        .mem_rd(mem_rd),
        .mem_reg_write(mem_reg_write),
        .wb_rd(wb_rd),
        .wb_reg_write(wb_reg_write),
        .forward1(ex_forward1),
        .forward2(ex_forward2)
    );

    logic [31:0] mem_forward_data;
    logic [31:0] ex_forwarded_data1;

    forwarding_mux forwarding_mux1(
        .register_data(ex_rs1_data),
        .mem_forward_data(mem_forward_data),
        .wb_forward_data(wb_write_data),
        .forward_type(ex_forward1),
        .forwarded_data(ex_forwarded_data1)
    );

    logic [31:0] ex_forwarded_data2;

    forwarding_mux forwarding_mux2(
        .register_data(ex_rs2_data),
        .mem_forward_data(mem_forward_data),
        .wb_forward_data(wb_write_data),
        .forward_type(ex_forward2),
        .forwarded_data(ex_forwarded_data2)
    );
    
    logic [31:0] ex_source1_data;
    logic [31:0] ex_source2_data;

    alu_control alu_ctrl(
        .pc(ex_pc),
        .rs1_data(ex_forwarded_data1),
        .rs2_data(ex_forwarded_data2),
        .imm(ex_imm),
        .alu_source1(ex_alu_source1),
        .alu_source2(ex_alu_source2),
        .alu_input1(ex_source1_data),
        .alu_input2(ex_source2_data)
    );

    logic [31:0] ex_alu_result;

    logic [31:0] ex_div_result;
    wire alu_op_enum ex_enabled_alu_op = alu_op_enabled(ex_alu_op) ? ex_alu_op : ALU_NONE;

    divider div_module(
        .clk(clk),
        .rst(rst),
        .alu_op(ex_enabled_alu_op),
        .dividend(ex_source1_data),
        .divisor(ex_source2_data),
        .stall(div_stall),
        .result(ex_div_result)
    );

    alu alu_module(
        .alu_op(ex_enabled_alu_op),
        .input1(ex_source1_data),
        .input2(ex_source2_data),
        .div_result(ex_div_result),
        .result(ex_alu_result)
    );

    branch_unit branch (
        .branch_type(ex_branch_type),
        .pc(ex_pc),
        .rs1_data(ex_forwarded_data1),
        .rs2_data(ex_forwarded_data2),
        .imm(ex_imm),
        .take_branch(take_branch),
        .branch_target(branch_target)
    );
    // #endregion EX

    // #region EX_MEM
    logic [31:0] mem_alu_result;
    logic [31:0] mem_rs2;
    logic [31:0] mem_pc_plus_4;
    logic [31:0] mem_imm;

    writeback_type_enum mem_writeback_type;
    store_type_enum mem_store_type;

    ex_mem_reg ex_mem_register(
        .clk(clk),
        .rst(rst),
        .flush(flush_ex_mem),
        .ex_alu_result(ex_alu_result),
        .ex_rs2(ex_forwarded_data2),
        .ex_rd(ex_rd),
        .ex_pc_plus_4(ex_pc_plus_4),
        .ex_imm(ex_imm),
        .ex_reg_write(ex_reg_write),
        .ex_writeback_type(ex_writeback_type),
        .ex_load_type(ex_load_type),
        .ex_store_type(ex_store_type),
        .mem_alu_result(mem_alu_result),
        .mem_rs2(mem_rs2),
        .mem_rd(mem_rd),
        .mem_pc_plus_4(mem_pc_plus_4),
        .mem_imm(mem_imm),
        .mem_reg_write(mem_reg_write),
        .mem_writeback_type(mem_writeback_type),
        .mem_load_type(mem_load_type),
        .mem_store_type(mem_store_type)
    );

    // #endregion EX_MEM
    
    // #region MEM

    logic [31:0] mem_read_data;
    logic [31:0] mem_write_data;
    logic [3:0] mem_byte_enable;
    logic [31:0] mem_load_result;

    load_store_unit lsu (
        .load_type(mem_load_type),
        .store_type(mem_store_type),
        .address(mem_alu_result),
        .memory_read_data(mem_read_data),
        .store_data(mem_rs2),
        .write_data(mem_write_data),
        .byte_enable(mem_byte_enable),
        .load_result(mem_load_result)
    );

    wire mem_is_io = (mem_alu_result[31:28] == 4'h1);
    wire mem_is_store = (mem_store_type != STORE_NONE);
    logic [31:0] io_read_data;
    logic [31:0] mem_ram_read_data;

    io_registers io(
        .clk(clk),
        .rst(rst),
        .write_enable(mem_is_store && mem_is_io),
        .address(mem_alu_result[3:0]),
        .write_data(mem_write_data),
        .read_data(io_read_data),
        .uart_tx(uart_tx),
        .measure(measure)
    );

    memory main_memory(
        .clk(clk),
        .fetch_address(if_pc),
        .instruction(if_instruction),
        .write_enable(mem_is_store && !mem_is_io),
        .byte_enable(mem_byte_enable),
        .address(mem_alu_result),
        .write_data(mem_write_data),
        .read_data(mem_ram_read_data)
    );

    assign mem_read_data = mem_is_io ? io_read_data : mem_ram_read_data;

    writeback_unit mem_forward_unit(
        .writeback_type(mem_writeback_type),
        .alu_result(mem_alu_result),
        .load_result(32'b0),
        .pc_plus_4(mem_pc_plus_4),
        .imm(mem_imm),
        .write_data(mem_forward_data)
    );
    // #endregion MEM

    // #region MEM_WB

    logic [31:0] wb_alu_result;
    logic [31:0] wb_load_result;
    logic [31:0] wb_pc_plus_4;
    logic [31:0] wb_imm;
    writeback_type_enum wb_writeback_type;
    mem_wb_reg mem_wb_register(
        .clk(clk),
        .rst(rst),
        .mem_alu_result(mem_alu_result),
        .mem_load_result(mem_load_result),
        .mem_pc_plus_4(mem_pc_plus_4),
        .mem_imm(mem_imm),
        .mem_rd(mem_rd),
        .mem_reg_write(mem_reg_write),
        .mem_writeback_type(mem_writeback_type),
        .wb_alu_result(wb_alu_result),
        .wb_load_result(wb_load_result),
        .wb_pc_plus_4(wb_pc_plus_4),
        .wb_imm(wb_imm),
        .wb_rd(wb_rd),
        .wb_reg_write(wb_reg_write),
        .wb_writeback_type(wb_writeback_type)
    );

    // #endregion MEM_WB

    // #region WB
    writeback_unit wb_unit(
        .alu_result(wb_alu_result),
        .load_result(wb_load_result),
        .pc_plus_4(wb_pc_plus_4),
        .imm(wb_imm),
        .writeback_type(wb_writeback_type),
        .write_data(wb_write_data)
    );

endmodule
