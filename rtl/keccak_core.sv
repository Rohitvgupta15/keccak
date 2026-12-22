// =====================================================================
// keccak_core : one Keccak-f[1600] sponge, function chosen at run time
//
//   mode = 2'd0 : SHA3-256  (rate 1088 = 17 lanes, suffix 0x06)  -> H
//   mode = 2'd1 : SHA3-512  (rate  576 =  9 lanes, suffix 0x06)  -> G
//   mode = 2'd2 : SHAKE128  (rate 1344 = 21 lanes, suffix 0x1F)  -> XOF
//   mode = 2'd3 : SHAKE256  (rate 1088 = 17 lanes, suffix 0x1F)  -> PRF, J
//
// Input  : streamed 64-bit little-endian lanes (byte 0 = in_data[7:0]).
//          Every beat carries 8 bytes except the last (in_last = 1),
//          which carries in_bytes = 0..8 bytes. An empty message is one
//          beat with in_last = 1, in_bytes = 0.
// Output : out_data[RATE-1:0] holds one rate block while out_valid = 1.
//            SHA3-256 -> out_data[255:0], 
//            SHA3-512 -> out_data[511:0]
//            SHAKE    -> pulse `squeeze` to get the next block.
// =====================================================================
module keccak_core (
    input  wire          clk,
    input  wire          rst_n,

    // control
    input  wire          start,       // trigger keccak
    input  wire [1:0]    mode,        
    output wire          busy,

    // input stream
    input  wire [63:0]   in_data,
    input  wire [3:0]    in_bytes,    // valid bytes in this beat (8 unless last)
    input  wire          in_last,
    input  wire          in_valid,
    output wire          in_ready,

    // output / squeeze
    output wire [1343:0] out_data,    // low out_bytes*8 bits are valid
    output wire [7:0]    out_bytes,   // rate in bytes: 136 / 72 / 168 / 136
    output wire          out_valid,
    input  wire          squeeze      // pulse while out_valid: next block
);

    localparam [1:0] M_SHA3_256 = 2'd0,
                     M_SHA3_512 = 2'd1,
                     M_SHAKE128 = 2'd2,
                     M_SHAKE256 = 2'd3;

    localparam [2:0] S_IDLE      = 3'd0,
                     S_ABSORB    = 3'd1,
                     S_PAD       = 3'd2,
                     S_PERM_GO   = 3'd3,
                     S_PERM_WAIT = 3'd4,
                     S_OUT       = 3'd5;

    reg  [2:0]    st, ret_st;           // ret_st : where to go after a permutation
    reg  [1:0]    mode_r;
    reg  [1599:0] S;                    // sponge state
    reg  [4:0]    lane_idx;             // next lane to absorb into
    reg  [4:0]    pad_lane;             // where the domain suffix goes
    reg  [2:0]    pad_byte;

    // ---------------- per-mode constants ----------------
    reg [4:0] rate_lanes;
    reg [7:0] suffix;
    always @(*) begin
        case (mode_r)
            M_SHA3_256: begin rate_lanes = 5'd17; suffix = 8'h06; end
            M_SHA3_512: begin rate_lanes = 5'd9;  suffix = 8'h06; end
            M_SHAKE128: begin rate_lanes = 5'd21; suffix = 8'h1F; end
            default:    begin rate_lanes = 5'd17; suffix = 8'h1F; end
        endcase
    end

    // ---------------- permutation ----------------
    wire          perm_start = (st == S_PERM_GO);
    wire [1599:0] perm_out;
    wire          perm_done;

    keccak_round u_perm (
        .clk      (clk),
        .rst_n    (rst_n),
        .start    (perm_start),
        .state_in (S),
        .state_out(perm_out),
        .done     (perm_done)
    );

    // ---------------- input beat helpers ----------------
    wire        accept  = in_valid && (st == S_ABSORB);
    wire [63:0] in_mask = (in_bytes >= 4'd8) ? {64{1'b1}}
                                             : ((64'd1 << (8 * in_bytes)) - 64'd1);
    wire [63:0] in_word = in_data & in_mask;

    // position of the suffix byte after the final beat
    wire [4:0]  last_pad_lane = (in_bytes >= 4'd8) ? lane_idx + 5'd1 : lane_idx;
    wire [2:0]  last_pad_byte = (in_bytes >= 4'd8) ? 3'd0 : in_bytes[2:0];

    integer L;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            st       <= S_IDLE;
            ret_st   <= S_IDLE;
            mode_r   <= 2'd0;
            S        <= 1600'd0;
            lane_idx <= 5'd0;
            pad_lane <= 5'd0;
            pad_byte <= 3'd0;
        end else begin
            case (st)
                // -------------------------------------------------
                S_IDLE, S_OUT: begin
                    if (start) begin
                        mode_r   <= mode;
                        S        <= 1600'd0;
                        lane_idx <= 5'd0;
                        st       <= S_ABSORB;
                    end else if (st == S_OUT && squeeze) begin
                        ret_st <= S_OUT;          // permute, then show next block
                        st     <= S_PERM_GO;
                    end
                end

                // -------------------------------------------------
                S_ABSORB: begin
                    if (accept) begin
                        for (L = 0; L < 25; L = L + 1)
                            if (L == lane_idx)
                                S[64*L +: 64] <= S[64*L +: 64] ^ in_word;

                        if (in_last) begin
                            if (last_pad_lane == rate_lanes) begin
                                // message ended exactly on a block boundary:
                                // permute this block, pad goes into a fresh one
                                pad_lane <= 5'd0;
                                pad_byte <= 3'd0;
                                ret_st   <= S_PAD;
                                st       <= S_PERM_GO;
                            end else begin
                                pad_lane <= last_pad_lane;
                                pad_byte <= last_pad_byte;
                                st       <= S_PAD;
                            end
                            lane_idx <= 5'd0;
                        end else if (lane_idx + 5'd1 == rate_lanes) begin
                            lane_idx <= 5'd0;              // block full
                            ret_st   <= S_ABSORB;
                            st       <= S_PERM_GO;
                        end else begin
                            lane_idx <= lane_idx + 5'd1;
                        end
                    end
                end

                // -------------------------------------------------
                // pad10*1 with domain suffix: suffix at pad position,
                // 0x80 in the last byte of the rate (they may overlap).
                S_PAD: begin : pad_blk
                    reg [1599:0] t;
                    t = S;
                    for (L = 0; L < 25; L = L + 1) begin
                        if (L == pad_lane)
                            t[64*L +: 64] = t[64*L +: 64] ^ ({56'd0, suffix} << (8 * pad_byte));
                        if (L == rate_lanes - 1)
                            t[64*L +: 64] = t[64*L +: 64] ^ {8'h80, 56'd0};
                    end
                    S      <= t;
                    ret_st <= S_OUT;
                    st     <= S_PERM_GO;
                end

                // -------------------------------------------------
                S_PERM_GO:   st <= S_PERM_WAIT;      // keccak_round loads S here
                S_PERM_WAIT: begin
                    if (perm_done) begin
                        S  <= perm_out;
                        st <= ret_st;
                    end
                end

                default: st <= S_IDLE;
            endcase
        end
    end

    assign in_ready  = (st == S_ABSORB);
    assign out_valid = (st == S_OUT);
    assign out_data  = S[1343:0];
    assign out_bytes = {rate_lanes, 3'b000};     // lanes * 8
    assign busy      = (st != S_IDLE) && (st != S_OUT);

endmodule
