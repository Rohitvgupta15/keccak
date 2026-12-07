// =========================================================
// Testbench (simulation only)
// =========================================================
module tb_keccak;

    parameter STATE_W   = 1600;
    parameter CAPACITY  = 512;
    parameter LANE_W    = 64;
    parameter MAX_WORDS = 64;
    parameter MEM_FILE  = "rtl/keccak_msg.mem";

    localparam RATE      = STATE_W - CAPACITY;
    localparam BPW       = LANE_W / 8;

    reg                clk;
    reg                rst_n;
    reg                start;
    reg                absorb_ready;
    reg  [9:0]         msg_bits;
    wire [STATE_W-1:0] m;
    wire               blk_valid, blk_last, done;

    integer            i, j;

    message_padding #(
        .STATE_W   (STATE_W),
        .CAPACITY  (CAPACITY),
        .LANE_W    (LANE_W),
        .MAX_WORDS (MAX_WORDS)
    ) k1 (
        .clk          (clk),
        .rst_n        (rst_n),
        .msg_bits    (msg_bits),
        .start        (start),
        .absorb_ready (absorb_ready),
        .m            (m),
        .blk_valid    (blk_valid),
        .blk_last     (blk_last),
        .done         (done)
    );

    always #5 clk = ~clk;

    // ---------------- monitor ----------------
    always @(negedge clk) begin
        if (blk_valid)
            $display("[%0t] last=%0b\nm(r) = (0x%h)\n",$time, blk_last, m[RATE-1:0]);
    end
    initial begin
        $fsdbdumpfile("tb.fsdb");
        $fsdbdumpvars(0, tb_keccak);
    end
    // ---------------- stimulus ----------------
    initial begin
        clk          = 0;
        rst_n        = 0;
        start        = 0;
        absorb_ready = 1;
        msg_bits    = 0;

        // load message directly into DUT ROM, then count its bytes
        $readmemh(MEM_FILE, k1.rom);
        for (i = 0; i < MAX_WORDS; i = i + 1)
            for (j = 0; j < BPW; j = j + 1)
                if (k1.rom[i][j*8 +: 8] !== 8'hxx)
                    msg_bits = msg_bits + 1;
        $display("message length = %0d bytes", msg_bits);

        #10;
        rst_n = 1;
        start = 1;
        wait (done);
        #20;
        $finish;
    end

endmodule

