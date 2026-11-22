module hazard_unit import constants::*; (
    input load_type_enum ex_load_type,
    input logic [4:0] ex_rd,
    input logic [4:0] id_rs1,
    input logic [4:0] id_rs2,
    input logic div_stall,

    output logic stall_pc,
    output logic stall_if_id,
    output logic flush_id_ex,
    output logic stall_id_ex,
    output logic flush_ex_mem
);

    logic stall;

    assign stall = (ex_load_type != LOAD_NONE) && (ex_rd != 5'b0)
                   && ((ex_rd == id_rs1) || (ex_rd == id_rs2));

    assign stall_pc     = stall || div_stall;
    assign stall_if_id  = stall || div_stall;
    assign flush_id_ex  = stall && !div_stall;
    assign stall_id_ex  = div_stall;
    assign flush_ex_mem = div_stall;

endmodule
