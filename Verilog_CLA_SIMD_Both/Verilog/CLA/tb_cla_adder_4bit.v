`timescale 1ns / 1ps

module tb_cla_adder_4bit;

    reg        clk;
    reg  [3:0] a, b;
    reg        cin;
    wire [3:0] sum;
    wire       cout;

    reg  [3:0] ca, cb;
    reg        ccin;
    wire [3:0] cs;
    wire       ccout;

    integer errors_comb, errors_pipe, errors_wc;
    integer k;
    reg [4:0] expected;
    reg [8:0] vec;

    CLA_4BIT      dut_comb (.a(ca), .b(cb), .Cin(ccin), .S(cs), .Cout(ccout));
    CLA_ADDER_4BIT dut_pipe (.clk(clk), .a(a), .b(b), .cin(cin),
                             .sum(sum), .cout(cout));

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        $dumpfile("tb_cla_adder_4bit.vcd");
        $dumpvars(0, tb_cla_adder_4bit);
    end

    initial begin
        errors_comb = 0; errors_pipe = 0; errors_wc = 0;
        a = 0; b = 0; cin = 0; ca = 0; cb = 0; ccin = 0;

        for (k = 0; k < 512; k = k + 1) begin
            vec  = k[8:0];
            ca   = vec[3:0];
            cb   = vec[7:4];
            ccin = vec[8];
            #2;
            expected = ca + cb + ccin;
            if ({ccout, cs} !== expected) begin
                errors_comb = errors_comb + 1;
                $display("[COMB FAIL] A=%0d B=%0d Cin=%0d : got {Cout,S}=%b, expected %b",
                         ca, cb, ccin, {ccout, cs}, expected);
            end
        end
        $display("TEST 1 (combinational core, 512 vectors): %0d errors", errors_comb);

        @(negedge clk);
        for (k = 0; k < 514; k = k + 1) begin

            if (k >= 2) begin
                vec      = k - 2;
                expected = vec[3:0] + vec[7:4] + vec[8];
                if ({cout, sum} !== expected) begin
                    errors_pipe = errors_pipe + 1;
                    $display("[PIPE FAIL] vec %0d A=%0d B=%0d Cin=%0d : got %b, expected %b",
                             vec, vec[3:0], vec[7:4], vec[8], {cout, sum}, expected);
                end
            end

            if (k < 512) begin
                vec = k[8:0];
                a = vec[3:0]; b = vec[7:4]; cin = vec[8];
            end
            @(negedge clk);
        end
        $display("TEST 2 (pipelined adder, 512 vectors): %0d errors", errors_pipe);

        a = 4'b1111; b = 4'b0000; cin = 1'b0;
        repeat (3) @(negedge clk);
        for (k = 0; k < 8; k = k + 1) begin
            cin = ~cin;
            repeat (2) @(negedge clk);

            if (cin === 1'b1) begin
                if ({cout, sum} !== 5'b1_0000) begin
                    errors_wc = errors_wc + 1;
                    $display("[WC FAIL] Cin=1 expected 10000 got %b", {cout, sum});
                end
            end else begin
                if ({cout, sum} !== 5'b0_1111) begin
                    errors_wc = errors_wc + 1;
                    $display("[WC FAIL] Cin=0 expected 01111 got %b", {cout, sum});
                end
            end
        end
        $display("TEST 3 (worst-case Cin toggle): %0d errors", errors_wc);

        if (errors_comb == 0 && errors_pipe == 0 && errors_wc == 0)
            $display("*** ALL TESTS PASSED (1032 checks) ***");
        else
            $display("*** TESTS FAILED: comb=%0d pipe=%0d wc=%0d ***",
                     errors_comb, errors_pipe, errors_wc);
        $finish;
    end

endmodule
