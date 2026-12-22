module keccak_absorb#(
    // ---------------- User parameters ----------------
    parameter STATE_W   = 1600,                 // b : Keccak state width
    parameter CAPACITY  = 512,                  // c : 2 * output length
    parameter LANE_W    = 64,                   // ROM / lane word width
    parameter MAX_WORDS = 64,                   // ROM depth (in LANE_W words)
    parameter [7:0] DSUFFIX  = 8'h06,           // SHA3 domain suffix
    parameter [7:0] PAD_LAST = 8'h80,            // final pad bit
    parameter LEN_W     = $clog2(MAX_WORDS * LANE_W + 1)  // 10
)(
    input             clk,
    input             rst_n,
    input [LEN_W-1:0] msg_bits,
    input             start,
    output            done,
    output [STATE_W-1:0]    keccak_out 
);
parameter IDLE         = 2'b00,
          PADDING      = 2'b01,
          ABSORB       = 2'b10,
          KECCAK_ROUND = 2'b11;
          
reg [1:0] state,next_state;

reg start_message_pading;
reg absorb_ready;
wire [1599:0]  m;
wire           blk_valid;
wire           blk_last;
wire           message_padding_done;


reg [1599:0] absorb_out;
reg           start_keccak_round;
reg           last_blk;
wire [1599:0] keccak_round_out;
wire          keccak_round_done;

message_padding #(
    .STATE_W  (STATE_W),           // b : Keccak state width
    .CAPACITY (CAPACITY),          // c : 2 * output length
    .LANE_W   (LANE_W),            // ROM / lane word width
    .MAX_WORDS(MAX_WORDS),         // ROM depth (in LANE_W words)
    .DSUFFIX  (DSUFFIX),           // SHA3 domain suffix
    .PAD_LAST (PAD_LAST)           // final pad bit
) s1(
    .clk          (clk),
    .rst_n        (rst_n),
    .msg_bits    (msg_bits),
    .start        (start_message_pading),
    .absorb_ready (absorb_ready),           // keccak core can take a block
    .m            (m),                      // padded block
    .blk_valid    (blk_valid),              // m holds a valid block
    .blk_last     (blk_last),               // m is the final block
    .done         (message_padding_done)    // all blocks absorbed
);

keccak_round S3(
    .clk        (clk),
    .rst_n      (rst_n),
    .start      (start_keccak_round),
    .state_in   (absorb_out),   
    .state_out  (keccak_round_out),              
    .done       (keccak_round_done)
);
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        state              <= IDLE;
        absorb_out         <= '0;
        start_keccak_round <= 1'b0;
        last_blk           <= 1'b0;
    end
    else begin
        state              <= next_state;
        start_keccak_round <= (state == ABSORB);   
        if (state == ABSORB) begin
            absorb_out <= m ^ keccak_round_out;    
            last_blk   <= blk_last;               
        end
    end
end

always @(*) begin
    next_state           = state;
    start_message_pading = (state != IDLE);       
    absorb_ready         = 1'b0;
    case (state)
        IDLE: begin
            if (start)
                next_state = PADDING;
        end
        PADDING: begin
            if (blk_valid)
                next_state = ABSORB;
        end
        ABSORB: begin
            absorb_ready = 1'b1;                   
            next_state   = KECCAK_ROUND;
        end
        KECCAK_ROUND: begin
            if (keccak_round_done && !start_keccak_round)
                next_state = last_blk ? IDLE : PADDING;
        end
        default: next_state = IDLE;
    endcase
end

assign done      = last_blk && keccak_round_done && !start_keccak_round;
assign keccak_out = done ? keccak_round_out[STATE_W-1:0] : {STATE_W{1'b0}};
endmodule
