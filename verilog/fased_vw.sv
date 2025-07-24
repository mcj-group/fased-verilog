`include "adder.sv"


module fased_vw (
    input [7:0] a [31:0],
    input [1:0] w [31:0],
    input w4_mode,
    input w8_mode,
    input [31:0] accum_in,
    output [31:0] accum_out
);
    // Row of Radix-4 Booth recoders (shifters)
    logic [8:0] shift_blk_outs [31:0];
    generate
        genvar i;
        for (i = 0; i < 32; i = i + 4) begin : booth_recode_block
            booth_recode br_3 (
                .multiplicand(a[i+3][7:0]),
                .multiplier({w[i+3][1:0], !w4_mode ? 1'b0 : w[i+2][1]}),
                .product(shift_blk_outs[i+3]));
            booth_recode br_2 (
                .multiplicand(a[i+2][7:0]),
                .multiplier({w[i+2][1:0], w4_mode && w8_mode ? w[i+1][1] : 1'b0}),
                .product(shift_blk_outs[i+2]));
            booth_recode br_1 (
                .multiplicand(a[i+1][7:0]),
                .multiplier({w[i+1][1:0], !w4_mode ? 1'b0 : w[i][1]}),
                .product(shift_blk_outs[i+1]));
            booth_recode br_0 (
                .multiplicand(a[i][7:0]),
                .multiplier({w[i][1:0], 1'b0}),
                .product(shift_blk_outs[i]));
        end
    endgenerate
    // STAGE 0
    logic [11:0] stage_0_out [15:0];
    logic stage_0_out_signs [15:0];
     generate
        for (i = 0; i < 16; i = i + 1) begin : adder_stage_0
            logic [11:0] adder_b_inp_0;
            assign adder_b_inp_0 = w4_mode ? {shift_blk_outs[i*2+1][8], shift_blk_outs[i*2+1][8:0], 2'b00} : {{3{shift_blk_outs[i*2+1][8]}}, shift_blk_outs[i*2+1][8:0]};
            logic cin_0;
            assign cin_0 = w[i*2][1] ^ w[i*2+1][1];
            add #(.BIT_WIDTH(12)) adder_stage_0_shift_02 (
                .cin(cin_0),
                .a({{3{shift_blk_outs[i*2][8]}}, shift_blk_outs[i*2][8:0]}),
                .b(cin_0 ? ~adder_b_inp_0 : adder_b_inp_0),
                .cout(),
                .s(stage_0_out[i]));
            assign stage_0_out_signs[i] = w[i*2][1];
            
            // logic [11:0] adder_b_inp_1;
            // assign adder_b_inp_1 = (w4_mode ? {shift_blk_outs[i*4+3][8], shift_blk_outs[i*4+3][8:0], 2'b00} : {{3{shift_blk_outs[i*4+3][8]}}, shift_blk_outs[i*4+3][8:0]});
            // logic cin_1;
            // assign cin_1 = w[i*4+2][1] ^ w[i*4+3][1];
            // add #(.BIT_WIDTH(12)) adder_stage_0_shift_46 (
            //     .cin(cin_1),
            //     .a({{3{shift_blk_outs[i*4+2][8]}}, shift_blk_outs[i*4+2][8:0]}),
            //     .b(cin_1 ? ~adder_b_inp_1 : adder_b_inp_1),
            //     .cout(), 
            //     .s(stage_0_out[i*2+1]));
            // assign stage_0_out_signs[i*2+1] = w[i*4+2][1];
        end
    endgenerate
    //STAGE 1
    logic [15:0] stage_1_out [7:0];
    logic stage_1_out_signs [7:0];
    generate
        for (i = 0; i < 8; i = i + 1) begin : adder_stage_1
            logic [15:0] adder_b_inp;
            assign adder_b_inp = (w8_mode ? {stage_0_out[i*2+1][11:0], 4'b0000} : {{4{stage_0_out[i*2+1][11]}}, stage_0_out[i*2+1]});
            logic cin_1;
            assign cin_1 = stage_0_out_signs[i*2] ^ stage_0_out_signs[i*2+1];
            add #(.BIT_WIDTH(16)) adder_st_1 (
                .cin(cin_1),
                .a({{4{stage_0_out[i*2][11]}}, stage_0_out[i*2]}),
                .b(cin_1 ? ~adder_b_inp : adder_b_inp),
                .cout(),
                .s(stage_1_out[i]));
            assign stage_1_out_signs[i] = stage_0_out_signs[i*2];
        end
    endgenerate
    //STAGE 2
    logic [16:0] stage_2_out [3:0];
    logic stage_2_out_signs [3:0];
    generate
        for (i = 0; i < 4; i = i + 1) begin : adder_stage_2
            logic [16:0] adder_b_inp_st2;
            assign adder_b_inp_st2 = {{1{stage_1_out[i*2+1][15]}}, stage_1_out[i*2+1]};
            logic cin_2;
            assign cin_2 = stage_1_out_signs[i*2] ^ stage_1_out_signs[i*2+1];
            add #(.BIT_WIDTH(17)) adder_st_2 (
                .cin(cin_2),
                .a({{1{stage_1_out[i*2][15]}}, stage_1_out[i*2]}),
                .b(cin_2 ? ~adder_b_inp_st2 : adder_b_inp_st2),
                .cout(),
                .s(stage_2_out[i]));
            assign stage_2_out_signs[i] = stage_1_out_signs[i*2];
        end
    endgenerate
    //STAGE 3
    logic [17:0] stage_3_out [1:0];
    logic stage_3_out_signs [1:0];
    generate
        for (i = 0; i < 2; i = i + 1) begin : adder_stage_3
            logic [17:0] adder_b_inp_st3;
            assign adder_b_inp_st3 = {{1{stage_2_out[i*2+1][16]}}, stage_2_out[i*2+1]};
            logic cin_3;
            assign cin_3 = stage_2_out_signs[i*2] ^ stage_2_out_signs[i*2+1];
            add #(.BIT_WIDTH(18)) adder_st_3 (
                .cin(cin_3),
                .a({{1{stage_2_out[i*2][16]}}, stage_2_out[i*2]}),
                .b(cin_3 ? ~adder_b_inp_st3 : adder_b_inp_st3),
                .cout(),
                .s(stage_3_out[i]));
            assign stage_3_out_signs[i] = stage_2_out_signs[i*2];
        end
    endgenerate
    //STAGE 4
    logic [17:0] stage_4_out;
    logic stage_4_out_sign;
    generate
        for (i = 0; i < 1; i = i + 1) begin : adder_stage_4
            logic [17:0] adder_b_inp_st4;
            assign adder_b_inp_st4 = stage_3_out[i*2+1];
            logic cin_4;
            assign cin_4 = stage_3_out_signs[i*2] ^ stage_3_out_signs[i*2+1];
            add #(.BIT_WIDTH(18)) adder_st_4 (
                .cin(cin_4),
                .a(stage_3_out[i*2]),
                .b(cin_4 ? ~adder_b_inp_st4 : adder_b_inp_st4),
                .cout(),
                .s(stage_4_out));
            assign stage_4_out_sign = stage_3_out_signs[i*2];
        end
    endgenerate
    
    logic [17:0] stage_4_out_inv;
    assign stage_4_out_inv = stage_4_out_sign ? ~stage_4_out : stage_4_out;
    
    // Add the accum_val to the final result
    add #(.BIT_WIDTH(32)) final_adder (
        .cin(stage_4_out_sign),
        .a(accum_in),
        .b({{14{stage_4_out_inv[17]}}, stage_4_out_inv}),
        .cout(),
        .s(accum_out)
    );
endmodule


module booth_recode (
    input [7:0] multiplicand,
    input [2:0] multiplier,
    output logic [8:0] product
);
    
    always @(*) begin
        if (multiplier[1] ^ multiplier[0]) begin
            product = {multiplicand[7], multiplicand[7:0]};  // sign extend
        end else if (multiplier[2] ^ multiplier[1]) begin
            product = {multiplicand[7:0], 1'b0};  // shift left
        end else begin
            product = 9'b0;
        end
    end
endmodule