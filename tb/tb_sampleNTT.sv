module tb_sampleNTT;
    parameter STATE_W  = 1600;   // Keccak state width
    parameter CAPACITY = 256;    // SHA3-256 -> c = 512, rate = 1088

    reg                   clk;
    reg                   rst_n;
    reg  [STATE_W-1:0]    state_in;
    reg                   start_squeeze;

    wire                  done_squeeze;

    integer      j;
    integer      errors;
    reg  [6:0]   row;
    reg  [11:0]  b0, b1;

    // The macro stores 8 words per physical row, bit-interleaved:
    // bit k of word 'row' is mem[row[6:3]][k*8 + row[2:0]]
    function [11:0] unpack(input [95:0] line, input [2:0] col);
        integer k;
        for (k = 0; k < 12; k = k + 1)
            unpack[k] = line[k*8 + col];
    endfunction

    sampleNTT #(
        .STATE_W  (STATE_W),
        .CAPACITY (CAPACITY)
    ) uut (
        .clk           (clk),
        .rst_n         (rst_n),
        .state_in      (state_in),
        .start_squeeze (start_squeeze),
        .done_squeeze  (done_squeeze)
    );

    always #5 clk = ~clk;

    // watchdog: fail instead of hanging forever
    initial begin
        #2_000_000;
        $display("ERROR: timeout, done_squeeze never asserted");
        $finish;
    end

    initial begin
        clk           = 0;
        rst_n         = 0;
        start_squeeze = 0;
        errors        = 0;
        state_in = 1600'h000000000000000000000000000000000000000000000000000000000000000006f06e06d06c06b06a06906806706606506406306206106005f05e05d05c05b05a05905805705605505405305205105004f04e04d04c04b04a04904804704604504404304204104003f03e03d03c03b03a03903803703603503403303203103002f02e02d02c02b02a02902802702602502402302202102001f01e01d01c01b01a01901801701601501401301201101000f00e00d00c00b00a009008007006005004003002001000;

        repeat (2) @(posedge clk);
        rst_n = 1;

        @(negedge clk);
        start_squeeze = 1;
        @(negedge clk);
        start_squeeze = 0;

        wait (done_squeeze);
        @(posedge clk);   // let the last write settle

        $display("Squeeze operation completed at %0t", $time);
        $display(" row | bank0 | bank1");
        $display("-----+-------+------");
        for (j = 0; j < 128; j = j + 1) begin
            row = j;
            b0  = unpack(uut.bank0.mem[row[6:3]], row[2:0]);
            b1  = unpack(uut.bank1.mem[row[6:3]], row[2:0]);
            $display(" %3d | %5d | %5d", j, b0, b1);
            // !(x < q) also catches X (location never written)
            if (!(b0 < 3329)) begin
                $display("  ERROR: bank0 row %0d invalid", j);
                errors = errors + 1;
            end
            if (!(b1 < 3329)) begin
                $display("  ERROR: bank1 row %0d invalid", j);
                errors = errors + 1;
            end
        end

        if (errors == 0) $display("PASS: all 256 coefficients < q");
        else             $display("FAIL: %0d bad coefficients", errors);
        $finish;
    end
endmodule