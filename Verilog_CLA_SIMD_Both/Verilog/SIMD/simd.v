`timescale 1ns / 1ps

module TSPC_DFF_IN (input wire D, input wire CLK, output reg Q);
    initial Q = 1'b0;
    always @(posedge CLK) Q <= D;
endmodule

module TSPC_DFF_OUT (input wire D, input wire CLK, output reg Q);
    initial Q = 1'b0;
    always @(posedge CLK) Q <= D;
endmodule

module PG_JOINT_11T (input wire A, input wire B, output wire P, output wire G);
    assign P = A ^ B;
    assign G = A & B;
endmodule

module CARRY_STAGE_6T (input wire G, input wire P, input wire Cin,
                       output wire Cout_B);
    assign Cout_B = ~(G | (P & Cin));
endmodule

module CARRY_STAGE_8T (input wire G, input wire P, input wire Cin,
                       output wire Cout);
    wire Cout_B;
    assign Cout_B = ~(G | (P & Cin));
    assign Cout   = ~Cout_B;
endmodule

module CARRY_STAGE_AOI321 (input wire G1, input wire P1,
                           input wire G0, input wire P0,
                           input wire Cin,
                           output wire Cout, output wire Cout_B);
    assign Cout_B = ~(G1 | (P1 & G0) | (P1 & P0 & Cin));
    assign Cout   = ~Cout_B;
endmodule

module OR2_CELL (input wire A, input wire B, output wire Y);
    assign Y = A | B;
endmodule

module XOR2_OPT (input wire A, input wire B, output wire Y);
    assign Y = A ^ B;
endmodule

module XOR2_FROM_CB (input wire A, input wire B_BAR, output wire Y);
    assign Y = A ^ ~B_BAR;
endmodule

module MUX21_TG (input wire D0, input wire D1, input wire S, output wire Y);
    assign Y = S ? D1 : D0;
endmodule

module PG_BLOCK (input wire [3:0] a, input wire [3:0] b,
                 output wire [3:0] p, output wire [3:0] g);
    genvar i;
    generate
        for (i = 0; i < 4; i = i + 1) begin : g_pg
            PG_JOINT_11T u_pg (.A(a[i]), .B(b[i]), .P(p[i]), .G(g[i]));
        end
    endgenerate
endmodule

module CLA_ENGINE (input wire [3:0] p, input wire [3:0] g, input wire cin,
                   output wire c1_b,
                   output wire c2, output wire c2_b,
                   output wire c3_0, output wire c3_1,
                   output wire c4);
    wire c4_0, c4_1;

    CARRY_STAGE_6T XC1 (.G(g[0]), .P(p[0]), .Cin(cin), .Cout_B(c1_b));

    CARRY_STAGE_AOI321 XC2 (.G1(g[1]), .P1(p[1]), .G0(g[0]), .P0(p[0]),
                            .Cin(cin), .Cout(c2), .Cout_B(c2_b));

    assign c3_0 = g[2];
    OR2_CELL XOR_C3_1 (.A(g[2]), .B(p[2]), .Y(c3_1));

    CARRY_STAGE_8T XC4_0 (.G(g[3]), .P(p[3]), .Cin(c3_0), .Cout(c4_0));
    CARRY_STAGE_8T XC4_1 (.G(g[3]), .P(p[3]), .Cin(c3_1), .Cout(c4_1));

    MUX21_TG XMUX_C4 (.D0(c4_0), .D1(c4_1), .S(c2), .Y(c4));
endmodule

module SUM_BLOCK (input wire [3:0] p, input wire cin,
                  input wire c1_b, input wire c2, input wire c2_b,
                  input wire c3_0, input wire c3_1,
                  output wire [3:0] s);
    wire c3;
    wire p2_b;

    XOR2_OPT      XS0 (.A(p[0]), .B(cin), .Y(s[0]));
    XOR2_FROM_CB  XS1 (.A(p[1]), .B_BAR(c1_b), .Y(s[1]));

    assign p2_b = ~p[2];
    MUX21_TG      XS2 (.D0(p[2]), .D1(p2_b), .S(c2), .Y(s[2]));

    MUX21_TG      XMUX_C3 (.D0(c3_0), .D1(c3_1), .S(c2), .Y(c3));
    XOR2_OPT      XS3 (.A(p[3]), .B(c3), .Y(s[3]));
endmodule

module CLA_4BIT (input wire [3:0] a, input wire [3:0] b, input wire Cin,
                 output wire [3:0] S, output wire Cout);
    wire [3:0] p, g;
    wire c1_b, c2, c2_b, c3_0, c3_1;

    PG_BLOCK   XPG  (.a(a), .b(b), .p(p), .g(g));

    CLA_ENGINE XENG (.p(p), .g(g), .cin(Cin),
                     .c1_b(c1_b), .c2(c2), .c2_b(c2_b),
                     .c3_0(c3_0), .c3_1(c3_1), .c4(Cout));

    SUM_BLOCK  XSUM (.p(p), .cin(Cin), .c1_b(c1_b), .c2(c2), .c2_b(c2_b),
                     .c3_0(c3_0), .c3_1(c3_1), .s(S));
endmodule

module CARRY_GATE (input wire SIMD_MODE, output wire CIN1);
    assign CIN1 = ~SIMD_MODE;
endmodule

module SEL_DRV (input wire C4, output wire SEL, output wire SEL_B);
    assign SEL_B = ~C4;
    assign SEL   = C4;
endmodule

module SEL_MUX (input wire D0, input wire D1,
                input wire SEL, input wire SEL_B,
                output wire Y);
    assign Y = SEL ? D1 : D0;
endmodule

module BASELINE_CORE_8BIT (input wire [7:0] a, input wire [7:0] b, input wire Cin,
                           output wire [7:0] S, output wire Cout);
    wire c4;

    CLA_4BIT XCLA0 (.a(a[3:0]), .b(b[3:0]), .Cin(Cin), .S(S[3:0]), .Cout(c4));
    CLA_4BIT XCLA1 (.a(a[7:4]), .b(b[7:4]), .Cin(c4),  .S(S[7:4]), .Cout(Cout));
endmodule

module SIMD_CORE_8BIT (input wire [7:0] a, input wire [7:0] b, input wire Cin,
                       input wire SIMD_MODE,
                       output wire [7:0] S, output wire Cout_lo, output wire Cout);
    wire       c4, cin1, sel, sel_b;
    wire [3:0] h0_s, h1_s;
    wire       h0_cout, h1_cout;

    CLA_4BIT   XCLA0   (.a(a[3:0]), .b(b[3:0]), .Cin(Cin),  .S(S[3:0]), .Cout(c4));
    CARRY_GATE XCGATE  (.SIMD_MODE(SIMD_MODE), .CIN1(cin1));
    CLA_4BIT   XCLA1_0 (.a(a[7:4]), .b(b[7:4]), .Cin(1'b0), .S(h0_s),   .Cout(h0_cout));
    CLA_4BIT   XCLA1_1 (.a(a[7:4]), .b(b[7:4]), .Cin(cin1), .S(h1_s),   .Cout(h1_cout));
    SEL_DRV    XSDRV   (.C4(c4), .SEL(sel), .SEL_B(sel_b));

    genvar i;
    generate
        for (i = 0; i < 4; i = i + 1) begin : g_mux
            SEL_MUX XSMUX (.D0(h0_s[i]), .D1(h1_s[i]), .SEL(sel), .SEL_B(sel_b), .Y(S[4 + i]));
        end
    endgenerate
    SEL_MUX XCMUX (.D0(h0_cout), .D1(h1_cout), .SEL(sel), .SEL_B(sel_b), .Y(Cout));

    assign Cout_lo = sel;
endmodule

module SIMD_ADDER_8BIT (
    input  wire       clk,
    input  wire [7:0] a,
    input  wire [7:0] b,
    input  wire       cin,
    input  wire       simd_mode,
    output wire [7:0] sum,
    output wire       cout_lo,
    output wire       cout,
    output wire [7:0] pmod_sum,
    output wire       pmod_cout_lo,
    output wire       pmod_cout
);
    wire [7:0] a_q, b_q;
    wire       cin_q, mode_q;
    wire [7:0] s_int;
    wire       cout_lo_int, cout_int;

    genvar i;
    generate
        for (i = 0; i < 8; i = i + 1) begin : g_in
            TSPC_DFF_IN XDA (.D(a[i]), .CLK(clk), .Q(a_q[i]));
            TSPC_DFF_IN XDB (.D(b[i]), .CLK(clk), .Q(b_q[i]));
        end
    endgenerate
    TSPC_DFF_IN XDCIN  (.D(cin),       .CLK(clk), .Q(cin_q));
    TSPC_DFF_IN XDMODE (.D(simd_mode), .CLK(clk), .Q(mode_q));

    SIMD_CORE_8BIT XCORE (.a(a_q), .b(b_q), .Cin(cin_q), .SIMD_MODE(mode_q),
                          .S(s_int), .Cout_lo(cout_lo_int), .Cout(cout_int));

    generate
        for (i = 0; i < 8; i = i + 1) begin : g_out
            TSPC_DFF_OUT XDS (.D(s_int[i]), .CLK(clk), .Q(sum[i]));
        end
    endgenerate
    TSPC_DFF_OUT XDCLO  (.D(cout_lo_int), .CLK(clk), .Q(cout_lo));
    TSPC_DFF_OUT XDCOUT (.D(cout_int),    .CLK(clk), .Q(cout));

    assign pmod_sum     = sum;
    assign pmod_cout_lo = cout_lo;
    assign pmod_cout    = cout;
endmodule
