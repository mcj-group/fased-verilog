`include "adder.sv"


module base_bfw (
    input wire logic [7:0] a [31:0],
    input wire logic [1:0] w [31:0],
    input [31:0] accum_in,
    output [31:0] accum_out
);
    // Row of 32 8bx2b booth multipliers without padding
    logic [9:0] mult_outs [31:0];
    generate
        genvar i;
        for (i = 0; i < 32; i = i + 4) begin : mult_block
            bmult82 mult_inst_3 (
                .multiplicand(a[i+3][7:0]),
                .multiplier(w[i+3][1:0]),
                .product(mult_outs[i+3]));
            bmult82 mult_spec_inst_2 (
                .multiplicand(a[i+2][7:0]),
                .multiplier(w[i+2][1:0]),
                .product(mult_outs[i+2]));
            bmult82 mult_spec_inst_1 (
                .multiplicand(a[i+1][7:0]),
                .multiplier(w[i+1][1:0]),
                .product(mult_outs[i+1]));
            bmult82 mult_spec_inst_0 (
                .multiplicand(a[i][7:0]),
                .multiplier(w[i][1:0]),
                .product(mult_outs[i]));
        end
    endgenerate
    
    // Adder stages
    // STAGE 0
    logic [10:0] stage_0_out [15:0];
    generate
        for (i = 0; i < 16; i = i + 1) begin : adder_stage_0
            add_opt #(.BIT_WIDTH(11)) adder_stage_0_shift_02 (
                .a({mult_outs[i*2][9], mult_outs[i*2][9:0]}),
                .b({mult_outs[i*2+1][9], mult_outs[i*2+1][9:0]}),
                .cout(),
                .s(stage_0_out[i]));
        end
    endgenerate
    
    //STAGE 1
    logic [11:0] stage_1_out [7:0];
    generate
        for (i = 0; i < 8; i = i + 1) begin : adder_stage_1
            add_opt #(.BIT_WIDTH(12)) adder_st_1 (
                .a({stage_0_out[i*2][10], stage_0_out[i*2]}),
                .b({stage_0_out[i*2+1][10], stage_0_out[i*2+1]}),
                .cout(),
                .s(stage_1_out[i]));
        end
    endgenerate
    
    //STAGE 2
    logic [12:0] stage_2_out [3:0];
    generate
        for (i = 0; i < 4; i = i + 1) begin : adder_stage_2
            add_opt #(.BIT_WIDTH(13)) adder_st_2 (
                .a({stage_1_out[i*2][11], stage_1_out[i*2]}),
                .b({stage_1_out[i*2+1][11], stage_1_out[i*2+1]}),
                .cout(),
                .s(stage_2_out[i]));
        end
    endgenerate
    
    //STAGE 3
    logic [13:0] stage_3_out [1:0];
    generate
        for (i = 0; i < 2; i = i + 1) begin : adder_stage_3
            add_opt #(.BIT_WIDTH(14)) adder_st_3 (
                .a({stage_2_out[i*2][12], stage_2_out[i*2]}),
                .b({stage_2_out[i*2+1][12], stage_2_out[i*2+1]}),
                .cout(),
                .s(stage_3_out[i]));
        end
    endgenerate
    
    //STAGE 4
    logic [14:0] stage_4_out;
    generate
        for (i = 0; i < 1; i = i + 1) begin : adder_stage_4
            add_opt #(.BIT_WIDTH(15)) adder_st_4 (
                .a({stage_3_out[i*2][13], stage_3_out[i*2]}),
                .b({stage_3_out[i*2+1][13], stage_3_out[i*2+1]}),
                .cout(),
                .s(stage_4_out));
        end
    endgenerate
    
    // add_opt the accum_val to the final result
    add_opt #(.BIT_WIDTH(32)) final_adder (
        .a(accum_in),
        .b({{17{stage_4_out[14]}}, stage_4_out}),
        .cout(),
        .s(accum_out)
    );

endmodule


module bmult82 (
    input logic [7:0] multiplicand,
    input logic [1:0] multiplier,
    output logic [9:0] product
);
    logic [9:0] product_unsigned;    
    always @(*) begin
        if (multiplier[0]) begin
            product_unsigned = {{2{multiplicand[7]}}, multiplicand[7:0]};
        end else if (multiplier[1]) begin
            product_unsigned = {{1{multiplicand[7]}}, multiplicand[7:0], 1'b0};
        end else begin
            product_unsigned = 10'b0;
        end
    end
    
    add_sub #(.BIT_WIDTH(10)) adder (
        .cin(multiplier[1]),
        .a(10'b0),
        .b(product_unsigned),
        .cout(),
        .s(product)
    );
endmodule