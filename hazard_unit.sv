module hazard_unit import constants::*; (
    input load_type_enum ex_load_type,
    input logic [4:0] ex_rd,
    input load_type_enum mem_load_type,
    input logic [4:0] mem_rd,
    input logic [4:0] id_rs1,
    input logic [4:0] id_rs2,

    output logic stall_pc,
    output logic stall_if_id,
    output logic flush_id_ex
);

    logic ex_hit, mem_hit, stall;
    
    assign ex_hit  = (ex_load_type != LOAD_NONE) && (ex_rd != 5'b0)
                     && ((ex_rd == id_rs1) || (ex_rd == id_rs2));
    assign mem_hit = (mem_load_type != LOAD_NONE) && (mem_rd != 5'b0)
                     && ((mem_rd == id_rs1) || (mem_rd == id_rs2));
    assign stall   = ex_hit || mem_hit;

    assign stall_pc    = stall;
    assign stall_if_id = stall;
    assign flush_id_ex = stall;

endmodule
