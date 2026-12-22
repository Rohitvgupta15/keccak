// =========================================================
// Testbench (simulation only)
// =========================================================
module tb_keccak_absorb;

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
    reg  [12:0]        msg_bits;     // Widened to hold up to 4096 bits (MAX_WORDS * LANE_W)
    wire               done;
    wire   [STATE_W-1:0]     keccak_out;

    integer            i, b;
    reg                found;

    keccak_absorb #(
        .STATE_W   (STATE_W),
        .CAPACITY  (CAPACITY),
        .LANE_W    (LANE_W),
        .MAX_WORDS (MAX_WORDS)
    ) ks1 (
        .clk          (clk),
        .rst_n        (rst_n),
        .msg_bits    (msg_bits),    // Pass bit count directly (removed *8)
        .start        (start),
        .done         (done),
        .keccak_out    (keccak_out)
    );

    always #5 clk = ~clk;

    // initial begin
    //     $dumpfile("tb.vcd");
    //     $dumpvars(1, tb_keccakq);
    // end

    // ---------------- stimulus ----------------
    initial begin
        clk      = 0;
        rst_n    = 0;
        start    = 0;
        msg_bits = 0;

        for (i = 0; i < MAX_WORDS; i = i + 1)
            ks1.s1.rom[i] = {LANE_W{1'bx}};

        $readmemh(MEM_FILE, ks1.s1.rom);

  
        found = 0;
        for (i = MAX_WORDS - 1; i >= 0; i = i - 1) begin
            for (b = LANE_W - 1; b >= 0; b = b - 1) begin
                if (!found && (ks1.s1.rom[i][b] === 1'b1)) begin
                    msg_bits = (i * LANE_W) + b + 1;
                    found    = 1;
                end
            end
        end

        // MSB-scan cannot see trailing 0 bits (e.g. 30-bit msg 0x197B5853 has bit29=0):
        // override with +MSG_BITS=<n>
        if ($value$plusargs("MSG_BITS=%d", msg_bits))
            $display("message length overridden by +MSG_BITS");
        $display("message length = %0d bit", msg_bits);

        #10;
        rst_n = 1;
        start = 1;
        @(posedge clk);                        // FSM samples start here
        @(negedge clk) start = 0;              // drop it safely after the edge
        @(posedge clk); 
        #50;
        $display("num block      = %h", ks1.s1.num_blocks);
        $display("Message len    = %h", ks1.s1.msg_len);
        $display("Absorb message = %h", ks1.absorb_out);
        wait (done);
        $display("hello");
        @(posedge clk);
        $display("[%0t] keccak_out = %h", $time, keccak_out);
        #20;
        
        $finish;
    end

    always @(posedge ks1.keccak_round_done)
        $display("[%0t] block done, state = %h", $time, ks1.keccak_round_out);

endmodule

