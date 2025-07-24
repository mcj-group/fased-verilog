`include "adder.sv"


module fased_fw (
    input wire logic [7:0] a [31:0],
    input wire logic [1:0] w [31:0],
    input [31:0] accum_in,
    output [31:0] accum_out
);
    // Row of Radix-4 Booth recoders (shifters)
    logic [8:0] shift_blk_outs [31:0];
    generate
        genvar i;
        for (i = 0; i < 32; i = i + 4) begin : booth_recode_block
            booth_rec mult_inst_3 (
                .multiplicand(a[i+3][7:0]),
                .multiplier(w[i+3][1:0]),
                .product(shift_blk_outs[i+3]));
            booth_rec mult_spec_inst_2 (
                .multiplicand(a[i+2][7:0]),
                .multiplier(w[i+2][1:0]),
                .product(shift_blk_outs[i+2]));
            booth_rec mult_spec_inst_1 (
                .multiplicand(a[i+1][7:0]),
                .multiplier(w[i+1][1:0]),
                .product(shift_blk_outs[i+1]));
            booth_rec mult_spec_inst_0 (
                .multiplicand(a[i][7:0]),
                .multiplier(w[i][1:0]),
                .product(shift_blk_outs[i]));
        end
    endgenerate
    
    // Adder tree stages
    // STAGE 0
    logic [9:0] stage_0_out [15:0];
    logic stage_0_out_signs [15:0];
    generate
        for (i = 0; i < 16; i = i + 1) begin : adder_stage_0
            logic cin_st0;
            assign cin_st0 = w[i*2][1] ^ w[i*2+1][1];
            logic [9:0] b_in;
            assign b_in = {shift_blk_outs[i*2+1][8], shift_blk_outs[i*2+1][8:0]};
            // Use the booth recoder outputs directly
            add #(.BIT_WIDTH(10)) adder_stage_0_shift_02 (
                .cin(cin_st0),
                .a({shift_blk_outs[i*2][8], shift_blk_outs[i*2][8:0]}),
                .b(cin_st0 ? ~b_in : b_in),
                .cout(),
                .s(stage_0_out[i]));
            assign stage_0_out_signs[i] = w[i*2][1];
        end
    endgenerate
    
    //STAGE 1
    logic [10:0] stage_1_out [7:0];
    logic stage_1_out_signs [7:0];
    generate
        for (i = 0; i < 8; i = i + 1) begin : adder_stage_1
            logic cin_st1;
            assign cin_st1 = stage_0_out_signs[i*2] ^ stage_0_out_signs[i*2+1];
            logic [10:0] b_in_st1;
            assign b_in_st1 = {stage_0_out[i*2+1][9], stage_0_out[i*2+1][9:0]};
            add #(.BIT_WIDTH(11)) adder_st_1 (
                .cin(cin_st1),
                .a({stage_0_out[i*2][9], stage_0_out[i*2][9:0]}),
                .b(cin_st1 ? ~b_in_st1 : b_in_st1),
                .cout(),
                .s(stage_1_out[i]));
            assign stage_1_out_signs[i] = stage_0_out_signs[i*2];
        end
    endgenerate
    
    //STAGE 2
    logic [11:0] stage_2_out [3:0];
    logic stage_2_out_signs [3:0];
    generate
        for (i = 0; i < 4; i = i + 1) begin : adder_stage_2
            logic cin_st2;
            assign cin_st2 = stage_1_out_signs[i*2] ^ stage_1_out_signs[i*2+1];
            logic [11:0] b_in_st2;
            assign b_in_st2 = {stage_1_out[i*2+1][10], stage_1_out[i*2+1]};
            add #(.BIT_WIDTH(12)) adder_st_2 (
                .cin(cin_st2),
                .a({stage_1_out[i*2][10], stage_1_out[i*2]}),
                .b(cin_st2 ? ~b_in_st2 : b_in_st2),
                .cout(),
                .s(stage_2_out[i]));
            assign stage_2_out_signs[i] = stage_1_out_signs[i*2];
        end
    endgenerate
    
    //STAGE 3
    logic [12:0] stage_3_out [1:0];
    logic stage_3_out_signs [1:0];
    generate
        for (i = 0; i < 2; i = i + 1) begin : adder_stage_3
            logic cin_st3;
            assign cin_st3 = stage_2_out_signs[i*2] ^ stage_2_out_signs[i*2+1];
            logic [12:0] b_in_st3;
            assign b_in_st3 = {stage_2_out[i*2+1][11], stage_2_out[i*2+1]};
            add #(.BIT_WIDTH(13)) adder_st_3 (
                .cin(cin_st3),
                .a({stage_2_out[i*2][11], stage_2_out[i*2]}),
                .b(cin_st3 ? ~b_in_st3 : b_in_st3),
                .cout(),
                .s(stage_3_out[i]));
            assign stage_3_out_signs[i] = stage_2_out_signs[i*2];
        end
    endgenerate
    
    //STAGE 4
    logic [13:0] stage_4_out;
    logic stage_4_out_sign;
    generate
        for (i = 0; i < 1; i = i + 1) begin : adder_stage_4
            logic cin_st4;
            assign cin_st4 = stage_3_out_signs[i*2] ^ stage_3_out_signs[i*2+1];
            logic [13:0] b_in_st4;
            assign b_in_st4 = {stage_3_out[i*2+1][12], stage_3_out[i*2+1]};
            add #(.BIT_WIDTH(14)) adder_st_4 (
                .cin(cin_st4),
                .a({stage_3_out[i*2][12], stage_3_out[i*2]}),
                .b(cin_st4 ? ~b_in_st4 : b_in_st4),
                .cout(),
                .s(stage_4_out));
            assign stage_4_out_sign = stage_3_out_signs[i*2];
        end
    endgenerate
    
    // Add the accum_val to the final result
    add #(.BIT_WIDTH(32)) final_adder (
        .cin(stage_4_out_sign),
        .a(accum_in),
        .b(stage_4_out_sign ? ~{{18{stage_4_out[13]}}, stage_4_out} : {{18{stage_4_out[13]}}, stage_4_out}),
        .cout(),
        .s(accum_out)
    );
endmodule


module booth_rec (
    input logic [7:0] multiplicand,
    input logic [1:0] multiplier,
    output logic [8:0] product
);
    always @(*) begin
        case (multiplier)
            2'b00: product = 9'b0;
            2'b01: product = {multiplicand[7], multiplicand[7:0]};
            2'b10: product = {multiplicand[7:0], 1'b0};
            2'b11: product = {multiplicand[7], multiplicand[7:0]};
        endcase
    end
endmodule
