
module half_addr(
    input a,
    input b,
    output s,
    output c
);
  assign s = a^b;
  assign c = a & b;
endmodule

module full_adder(
    input ain,
    input bin,
    input cin,
    output sum,
    output cout
);
  wire s, c0, c1;
  half_addr HA1 (.a(ain), .b(bin), .s(s), .c(c0));
  half_addr HA2 (.a(s), .b(cin), .s(sum), .c(c1));
  assign cout = c0 | c1;
endmodule


// adder with added mux/inverter for subtraction
module add_sub #(parameter BIT_WIDTH=8) (
    input logic cin,
    input logic [BIT_WIDTH-1:0] a,
    input logic [BIT_WIDTH-1:0] b,
    output logic cout,
    output logic [BIT_WIDTH-1:0] s
);
    logic [BIT_WIDTH:0] carry; 
    assign carry[0] = cin;
    
    generate
        genvar j;
        for (j = 0; j < BIT_WIDTH; j = j + 1) begin
            full_adder FA(.ain(a[j]), .bin(cin ? ~b[j] : b[j]), .cin(carry[j]), .cout(carry[j+1]), .sum(s[j]));
        end
    endgenerate
    assign cout = carry[BIT_WIDTH];
endmodule


module add #(parameter BIT_WIDTH=8) (
    input logic cin,
    input logic [BIT_WIDTH-1:0] a,
    input logic [BIT_WIDTH-1:0] b,
    output logic cout,
    output logic [BIT_WIDTH-1:0] s
);
    logic [BIT_WIDTH:0] carry; 
    assign carry[0] = cin;
    generate
        genvar i;
        for (i = 0; i < BIT_WIDTH; i = i + 1) begin
            full_adder FA(.ain(a[i]), .bin(b[i]), .cin(carry[i]), .cout(carry[i+1]), .sum(s[i]));
        end
    endgenerate
    assign cout = carry[BIT_WIDTH];
endmodule


module add_opt #(parameter BIT_WIDTH=8) (
    input logic [BIT_WIDTH-1:0] a,
    input logic [BIT_WIDTH-1:0] b,
    output logic cout,
    output logic [BIT_WIDTH-1:0] s
);
    logic [BIT_WIDTH:1] carry; 
    half_addr HA (.a(a[0]), .b(b[0]), .s(s[0]), .c(carry[1]));
    generate
        genvar i;
        for (i = 1; i < BIT_WIDTH; i = i + 1) begin
            full_adder FA(.ain(a[i]), .bin(b[i]), .cin(carry[i]), .cout(carry[i+1]), .sum(s[i]));
        end
    endgenerate
    assign cout = carry[BIT_WIDTH];
endmodule