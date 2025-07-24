`include "adder.sv"



module base_bvw (
    input [7:0] a [31:0],
    input [1:0] w [31:0],
    input w4_mode,
    input w8_mode,
    input [31:0] accum_in,
    output [31:0] accum_out
);
    // Row of 8bx2b booth multipliers with padding
    logic [9:0] mult_outs [31:0];
    generate
        genvar i;
        for (i = 0; i < 32; i = i + 4) begin
            bmult mult_3 (
                .multiplicand(a[i+3][7:0]),
                .multiplier({w[i+3][1:0], !w4_mode ? 1'b0 : w[i+2][1]}),
                .product(mult_outs[i+3]));
            bmult mult_2 (
                .multiplicand(a[i+2][7:0]),
                .multiplier({w[i+2][1:0], w4_mode && w8_mode ? w[i+1][1] : 1'b0}),
                .product(mult_outs[i+2]));
            bmult mult_1 (
                .multiplicand(a[i+1][7:0]),
                .multiplier({w[i+1][1:0], !w4_mode ? 1'b0 : w[i][1]}),
                .product(mult_outs[i+1]));
            bmult mult_0 (
                .multiplicand(a[i][7:0]),
                .multiplier({w[i][1:0], 1'b0}),
                .product(mult_outs[i]));
        
        end
    endgenerate
    
    // shift by 0 or 2 bits of multiplier outputs
    logic [11:0] mult_outs_0 [7:0];
    logic [11:0] mult_outs_1 [7:0];
    logic [11:0] mult_outs_2 [7:0];
    logic [11:0] mult_outs_3 [7:0];
    generate
        for (i = 0; i < 8; i = i + 1) begin : shift_block_2
            assign mult_outs_0[i] = {{2{mult_outs[i*4][9]}}, mult_outs[i*4]};
            assign mult_outs_1[i] = w4_mode ? {mult_outs[i*4+1], 2'b0} : {{2{mult_outs[i*4+1][9]}}, mult_outs[i*4+1]};
            assign mult_outs_2[i] = {{2{mult_outs[i*4+2][9]}}, mult_outs[i*4+2]};
            assign mult_outs_3[i] = w4_mode ? {mult_outs[i*4+3], 2'b0} : {{2{mult_outs[i*4+3][9]}}, mult_outs[i*4+3]};
        end
    endgenerate
    
    // Adder tree stages
    //STAGE 0
    logic [12:0] adder_stage_0_out_01 [7:0];
    logic [12:0] adder_stage_0_out_23 [7:0];
    generate
        for (i = 0; i < 8; i = i + 1) begin : adder_stage_0
            add_opt #(.BIT_WIDTH(13)) adder_stage_0_shift_02 (
                .a({mult_outs_0[i][11], mult_outs_0[i]}),
                .b({mult_outs_1[i][11], mult_outs_1[i]}),
                .cout(),
                .s(adder_stage_0_out_01[i]));
            add_opt #(.BIT_WIDTH(13)) adder_stage_0_shift_810 (
                .a({mult_outs_2[i][11], mult_outs_2[i]}),
                .b({mult_outs_3[i][11], mult_outs_3[i]}),
                .cout(),
                .s(adder_stage_0_out_23[i]));
        end
    endgenerate
    
    // shift/sign extention by 4 of stage 0 outputs
    logic [16:0] adder_stage_0_out_01_extended [7:0];
    logic [16:0] adder_stage_0_out_23_extended [7:0];
    generate
        for (i = 0; i < 8; i = i + 1) begin : shift_block_4
            assign adder_stage_0_out_01_extended[i] = {{4{adder_stage_0_out_01[i][12]}}, adder_stage_0_out_01[i]};
            assign adder_stage_0_out_23_extended[i] = w8_mode ? {adder_stage_0_out_23[i], 4'b0} : {{4{adder_stage_0_out_23[i][12]}}, adder_stage_0_out_23[i]};
        end
    endgenerate
    
    //STAGE 1
    logic [16:0] stage_1_out [7:0];
    generate
        for (i = 0; i < 8; i = i + 1) begin : adder_stage_1
            add_opt #(.BIT_WIDTH(17)) adder_st_1 (
                .a(adder_stage_0_out_01_extended[i]),
                .b(adder_stage_0_out_23_extended[i]),
                .cout(),
                .s(stage_1_out[i]));
        end
    endgenerate
    
    //STAGE 2
    // 18 bits is the largest the output can get, so we do not increase the bit width past that
    logic [17:0] stage_2_out [3:0];
    generate
        for (i = 0; i < 4; i = i + 1) begin
            add_opt #(.BIT_WIDTH(18)) adder_st_2 (
                .a({stage_1_out[i*2][16], stage_1_out[i*2]}),
                .b({stage_1_out[i*2+1][16], stage_1_out[i*2+1]}),
                .cout(),
                .s(stage_2_out[i]));
        end
    endgenerate
    
    //STAGE 3
    logic [17:0] stage_3_out [1:0];
    generate
        for (i = 0; i < 2; i = i + 1) begin
            add_opt #(.BIT_WIDTH(18)) adder_st_3 (
                .a(stage_2_out[i*2]),
                .b(stage_2_out[i*2+1]),
                .cout(),
                .s(stage_3_out[i]));
        end
    endgenerate
    
    //STAGE 4
    logic [17:0] stage_4_out;
    generate
        for (i = 0; i < 1; i = i + 1) begin
            add_opt #(.BIT_WIDTH(18)) adder_st_4 (
                .a(stage_3_out[i*2]),
                .b(stage_3_out[i*2+1]),
                .cout(),
                .s(stage_4_out));
        end
    endgenerate
    
    // add_opt the accum_val to the final result
    add_opt #(.BIT_WIDTH(32)) final_adder (
        .a(accum_in),
        .b({{14{stage_4_out[17]}}, stage_4_out}),
        .cout(),
        .s(accum_out)
    );

endmodule


module bmult (
    input logic [7:0] multiplicand,
    input logic [2:0] multiplier,
    output logic [9:0] product
);
    logic [9:0] product_unsigned;    
    always @(*) begin
        if (multiplier[1] ^ multiplier[0]) begin
            product_unsigned = {{2{multiplicand[7]}}, multiplicand[7:0]};
        end else if (multiplier[2] ^ multiplier[1]) begin
            product_unsigned = {{1{multiplicand[7]}}, multiplicand[7:0], 1'b0};
        end else begin
            product_unsigned = 10'b0;
        end
    end
    
    add_sub #(.BIT_WIDTH(10)) adder (
        .cin(multiplier[2]),
        .a(10'b0),
        .b(product_unsigned),
        .cout(),
        .s(product)
    );
endmodule



