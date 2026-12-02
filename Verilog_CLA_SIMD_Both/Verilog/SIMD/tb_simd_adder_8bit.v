`timescale 1ns / 1ps

module tb_simd_adder_8bit;

    reg        clk;
    reg  [7:0] a, b;
    reg        cin, mode;
    wire [7:0] sum;
    wire       cout_lo, cout;

    reg  [7:0] ca, cb;
    reg        ccin, cmode;
    wire [7:0] cs, bs;
    wire       cclo, ccout, bcout;

    integer errors_comb, errors_base, errors_pipe, errors_wc, errors_dir;
    integer k, n;
    reg [17:0] vec;
    reg  [9:0] expected;

    function [9:0] ref_simd;
        input [7:0] ra, rb;
        input       rcin, rmode;
        reg   [4:0] lo, hi;
        begin
            lo = ra[3:0] + rb[3:0] + rcin;
            hi = ra[7:4] + rb[7:4] + (rmode ? 1'b0 : lo[4]);
            ref_simd = {hi[4], lo[4], hi[3:0], lo[3:0]};
        end
    endfunction

    SIMD_CORE_8BIT     dut_comb (.a(ca), .b(cb), .Cin(ccin), .SIMD_MODE(cmode),
                                 .S(cs), .Cout_lo(cclo), .Cout(ccout));
    BASELINE_CORE_8BIT dut_base (.a(ca), .b(cb), .Cin(ccin), .S(bs), .Cout(bcout));
    SIMD_ADDER_8BIT    dut_pipe (.clk(clk), .a(a), .b(b), .cin(cin), .simd_mode(mode),
                                 .sum(sum), .cout_lo(cout_lo), .cout(cout));

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        errors_comb = 0; errors_base = 0; errors_pipe = 0; errors_wc = 0; errors_dir = 0;
        a = 0; b = 0; cin = 0; mode = 0; ca = 0; cb = 0; ccin = 0; cmode = 0;

        for (n = 0; n < 2; n = n + 1) begin
            cmode = n[0];
            for (k = 0; k < 131072; k = k + 1) begin
                vec  = k;
                ca   = vec[7:0];
                cb   = vec[15:8];
                ccin = vec[16];
                #1;
                expected = ref_simd(ca, cb, ccin, cmode);
                if ({ccout, cclo, cs} !== expected) begin
                    errors_comb = errors_comb + 1;
                    if (errors_comb <= 10)
                        $display("[COMB FAIL] mode=%0d A=%h B=%h Cin=%0d : got {Cout,Cout_lo,S}=%b, expected %b",
                                 cmode, ca, cb, ccin, {ccout, cclo, cs}, expected);
                end
                if (!cmode && ({bcout, bs} !== {ccout, cs})) begin
                    errors_base = errors_base + 1;
                    if (errors_base <= 10)
                        $display("[BASE FAIL] A=%h B=%h Cin=%0d : baseline %b, SIMD mode 0 %b",
                                 ca, cb, ccin, {bcout, bs}, {ccout, cs});
                end
            end
        end
        $display("TEST 1 (combinational core, 2 x 131072 vectors): %0d errors, baseline mismatches %0d",
                 errors_comb, errors_base);

        @(negedge clk);
        for (k = 0; k < 262144 + 2; k = k + 1) begin
            if (k >= 2) begin
                vec      = k - 2;
                expected = ref_simd(vec[7:0], vec[15:8], vec[16], vec[17] ^ vec[0]);
                if ({cout, cout_lo, sum} !== expected) begin
                    errors_pipe = errors_pipe + 1;
                    if (errors_pipe <= 10)
                        $display("[PIPE FAIL] vec %0d mode=%0d A=%h B=%h Cin=%0d : got %b, expected %b",
                                 vec, vec[17] ^ vec[0], vec[7:0], vec[15:8], vec[16],
                                 {cout, cout_lo, sum}, expected);
                end
            end
            if (k < 262144) begin
                vec = k;
                a = vec[7:0]; b = vec[15:8]; cin = vec[16]; mode = vec[17] ^ vec[0];
            end
            @(negedge clk);
        end
        $display("TEST 2 (pipelined adder, 262144 vectors, mode toggling): %0d errors", errors_pipe);

        $dumpfile("tb_simd_adder_8bit.vcd");
        $dumpvars(0, tb_simd_adder_8bit);
        for (n = 0; n < 2; n = n + 1) begin
            a = 8'hFF; b = 8'h00; cin = 1'b0; mode = n[0];
            repeat (3) @(negedge clk);
            for (k = 0; k < 8; k = k + 1) begin
                cin = ~cin;
                repeat (2) @(negedge clk);
                expected = ref_simd(a, b, cin, mode);
                if ({cout, cout_lo, sum} !== expected) begin
                    errors_wc = errors_wc + 1;
                    $display("[WC FAIL] mode=%0d Cin=%0d expected %b got %b",
                             mode, cin, expected, {cout, cout_lo, sum});
                end
            end
        end
        $display("TEST 3 (worst-case 0xFF + 0x00, Cin toggle, both modes): %0d errors", errors_wc);

        $display("TEST 4 directed vectors:   mode  A    B   Cin | sum  cout_lo cout");
        directed(8'h0F, 8'h01, 1'b0);
        directed(8'hFF, 8'h01, 1'b0);
        directed(8'h88, 8'h88, 1'b0);
        directed(8'h7F, 8'h00, 1'b1);
        directed(8'hA5, 8'h5A, 1'b1);
        directed(8'h00, 8'h00, 1'b0);
        $display("TEST 4 (directed vectors): %0d errors", errors_dir);

        if (errors_comb == 0 && errors_base == 0 && errors_pipe == 0 &&
            errors_wc == 0 && errors_dir == 0)
            $display("*** ALL TESTS PASSED ***");
        else
            $display("*** TESTS FAILED: comb=%0d base=%0d pipe=%0d wc=%0d dir=%0d ***",
                     errors_comb, errors_base, errors_pipe, errors_wc, errors_dir);
        $finish;
    end

    task directed;
        input [7:0] ta, tb;
        input       tcin;
        integer     m;
        begin
            for (m = 0; m < 2; m = m + 1) begin
                a = ta; b = tb; cin = tcin; mode = m[0];
                repeat (2) @(negedge clk);
                expected = ref_simd(ta, tb, tcin, m[0]);
                $display("                            %0d   %h + %h + %0d  | %h     %0d      %0d %s",
                         m, ta, tb, tcin, sum, cout_lo, cout,
                         ({cout, cout_lo, sum} === expected) ? "ok" : "FAIL");
                if ({cout, cout_lo, sum} !== expected) errors_dir = errors_dir + 1;
            end
        end
    endtask

endmodule
