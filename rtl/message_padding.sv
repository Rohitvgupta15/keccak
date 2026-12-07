/*
    SHA3 message padding 
    b    = r (rate) + c (capacity)
    SHA3-256 : b = 1600, r = 1088, c = 512

    Usage:
      1. Drive msg_bits with the total message length in bytes.
      2. Assert start. Padded blocks are presented on m with
         blk_valid; a block is consumed when blk_valid && absorb_ready.
*/
module message_padding #(
    // ---------------- User parameters ----------------
    parameter STATE_W   = 1600,                 // b : Keccak state width
    parameter CAPACITY  = 512,                  // c : 2 * output length
    parameter LANE_W    = 64,                   // buffer / lane word width
    parameter MAX_WORDS = 64,                   // buffer depth (in LANE_W words)
    parameter [7:0] DSUFFIX  = 8'h06,           // SHA3 domain suffix
    parameter [7:0] PAD_LAST = 8'h80,           // final pad bit
    parameter LEN_W     = $clog2(MAX_WORDS * LANE_W + 1)  // 10
)(
    input  wire                 clk,
    input  wire                 rst_n,
    input  wire [LEN_W-1:0]     msg_bits,       // message length in bytes
    input  wire                 start,
    input  wire                 absorb_ready,    // keccak core can take a block
    output reg  [STATE_W-1:0]   m,               // padded block
    output reg                  blk_valid,       // m holds a valid block
    output reg                  blk_last,        // m is the final block
    output reg                  done             // all blocks absorbed
);

    // ---------------- Derived parameters ----------------  for SHA-256
    localparam RATE           = STATE_W - CAPACITY;            // 1088
    localparam BYTES_PER_WORD = LANE_W / 8;                    // 8
    localparam RATE_WORDS     = RATE / LANE_W;                 // 17
    localparam RATE_BYTES     = RATE / 8;                      // 136
    localparam MAX_BYTES      = MAX_WORDS * BYTES_PER_WORD;    // 512
    localparam MAX_BLOCKS     = MAX_BYTES / RATE_BYTES + 1;
    localparam COUNT_W        = $clog2(MAX_BLOCKS + 2);         // never wraps
    localparam BIDX_W         = $clog2(RATE_BYTES + 1);
    localparam BIT_RATE       = LANE_W * MAX_WORDS + 1;  // total bit count
    // ---------------- Storage / variables ----------------
    reg  [LANE_W-1:0]   rom [0:MAX_WORDS-1];
    reg  [COUNT_W-1:0]  count;
    reg  [STATE_W-1:0]  next_blk;
    reg  [7:0]          pad_byte;
    wire                load, accept;

    wire [10-1:0]  num_blocks;   // number of full RATE_BYTES blocks
    wire [10:0]   msg_len;      // bytes in last (partial) block

    integer k;                        // byte loop variable (static unroll)

    // =====================================================
    // Block count / tail length (divide by constant)
    // =====================================================
    assign num_blocks = msg_bits / RATE;
    assign msg_len    = msg_bits - num_blocks * RATE;

    // =====================================================
    // Build block for current count (full or padded last)
    // =====================================================
    
 reg [RATE-1:0] data_blk;
integer w;

always @(*) begin
    // 1. grab 17 words of the current block (same as a full block)
    for (w = 0; w < RATE_WORDS; w = w + 1)
        data_blk[w*64 +: 64] = rom[count*RATE_WORDS + w];

    next_blk = {STATE_W{1'b0}};
    if (count < num_blocks)
        next_blk[RATE-1:0] = data_blk;                         // full block
    else
    // for sha
        next_blk[RATE-1:0] =
              (data_blk & ~({RATE{1'b1}} << msg_len))          // keep msg_len bits, zero the rest (kills x)
            | ({{(RATE-3){1'b0}}, 3'b110} << msg_len)          // "0,1,1" suffix + first pad bit
            | ({1'b1, {(RATE-1){1'b0}}});                      // final pad bit at RATE-1
end

    // =====================================================
    // Handshake : hold block until (blk_valid && absorb_ready)
    // =====================================================
    assign accept = blk_valid && absorb_ready;
    assign load   = start && !done &&
                    (count <= num_blocks) &&
                    (!blk_valid || absorb_ready);      

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            m         <= {STATE_W{1'b0}};
            count     <= {COUNT_W{1'b0}};
            blk_valid <= 1'b0;
            blk_last  <= 1'b0;
            done      <= 1'b0;
        end
        else begin
            // current block consumed by core
            if (accept) begin
                blk_valid <= 1'b0;
                if (blk_last) done <= 1'b1;
            end

            // present next block
            if (load) begin
                m         <= next_blk;
                blk_valid <= 1'b1;
                blk_last  <= (count == num_blocks);
                count     <= count + 1'b1;
            end
        end
    end

endmodule
