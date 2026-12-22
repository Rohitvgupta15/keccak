module sampleNTT #(
    parameter STATE_W  = 1600,               // Keccak state width
    parameter CAPACITY = 256                 // SHAKE128 -> c = 256, rate = 1344
)(
    input                    clk,
    input                    rst_n,
    input  [STATE_W-1:0]     state_in,       // state AFTER absorb + first permutation
    input                    start_squeeze,
    output                   done_squeeze
);
    localparam Q      = 12'd3329;
    localparam RATE   = STATE_W - CAPACITY;  
    localparam GROUPS = RATE / 24;           // 45 groups of 3 bytes

    localparam IDLE    = 3'd0,
               SAMPLE  = 3'd1,
               PERMUTE = 3'd2,
               WAIT    = 3'd3,
               DONE    = 3'd4;

    reg  [2:0]         state;
    reg  [STATE_W-1:0] in;
    reg  [5:0]         grp;                  // 0..55 
    reg  [8:0]         cnt;                  // 0..256
    reg                start_keccak_round;

    wire [STATE_W-1:0] squeeze_out;
    wire               keccak_round_done;

    keccak_round S1 (
        .clk       (clk),
        .rst_n     (rst_n),
        .start     (start_keccak_round),
        .state_in  (in),
        .state_out (squeeze_out),
        .done      (keccak_round_done)
    );

    wire [11:0] d1   = in[grp*24      +: 12];
    wire [11:0] d2   = in[grp*24 + 12 +: 12];
    wire        ok1  = (d1 < Q) && (cnt  < 9'd256);
    wire [8:0]  cnt1 = cnt + ok1;
    wire        ok2  = (d2 < Q) && (cnt1 < 9'd256);
    wire [8:0]  cnt2 = cnt1 + ok2;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state              <= IDLE;
            in                 <= {STATE_W{1'b0}};
            grp                <= 6'd0;
            cnt                <= 9'd0;
            start_keccak_round <= 1'b0;
        end else begin
            start_keccak_round <= 1'b0;      // default: 1-cycle pulse
            case (state)
                IDLE: if (start_squeeze) begin
                    in    <= state_in;
                    grp   <= 6'd0;
                    cnt   <= 9'd0;
                    state <= SAMPLE;
                end

                SAMPLE: begin
                    cnt <= cnt2;

                    if (cnt2 == 9'd256)
                        state <= DONE;
                    else if (grp == GROUPS-1) begin
                        grp                <= 6'd0;
                        start_keccak_round <= 1'b1;   // squeeze next block
                        state              <= PERMUTE;
                    end else
                        grp <= grp + 6'd1;
                end

                PERMUTE: state <= WAIT;   // keccak_round latches start and goes in wait state

                WAIT: if (keccak_round_done) begin
                    in    <= squeeze_out;
                    state <= SAMPLE;
                end

                DONE: if (start_squeeze) begin   // allow a new run
                    in    <= state_in;
                    grp   <= 6'd0;
                    cnt   <= 9'd0;
                    state <= SAMPLE;
                end

                default: state <= IDLE;
            endcase
        end
    end

    assign done_squeeze = (state == DONE);

    // ---------------- coefficient SRAM: 2 banks of 128x12 ----------------
    // A[addr] is stored in bank = ^addr, row = addr[7:1].
    // addr and addr+1 can fall in the same bank (e.g. 1 and 2), but 2i and 2i+1
    // never do, and they share row i. So write only even/odd pairs: an unpaired
    // coefficient waits in 'hold' until its partner is accepted.
    reg  [11:0] hold;                                         // last accepted coefficient

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            hold <= 12'd0;
        else if (state == SAMPLE && (ok1 || ok2))
            hold <= ok2 ? d2 : d1;
    end

    wire        pair_we  = (state == SAMPLE) && (cnt[0] ? (ok1 || ok2) : (ok1 && ok2));
    wire [11:0] even_d   = cnt[0] ? hold : d1;                // A[2i]
    wire [11:0] odd_d    = (cnt[0] && ok1) ? d1 : d2;         // A[2i+1]
    wire [6:0]  sram_row = cnt[7:1];
    wire        swap     = ^sram_row;                         // 1: A[2i] goes to bank1, A[2i+1] to bank0
    wire [11:0] bank0_q, bank1_q;                             // read data, not used yet

    rf_sp_128 bank0(
        .CLK   (clk    ) ,
        .CEN   (~pair_we) ,
        .WEN   (~pair_we) ,
        .A     (sram_row) ,
        .D     (swap ? odd_d : even_d) ,
        .Q     (bank0_q) ,

       // fix (dont change)
        .CENY  (       ) ,
        .WENY  (       ) ,
        .AY    (       ) ,
        .DY    (       ) ,
        .EMA   (3'b0   ) ,
        .EMAW  (2'b0   ) ,
        .EMAS  (1'b0   ) ,
        .TEN   (1'b1   ) ,
        .BEN   (1'b1   ) ,
        .TCEN  (1'b1   ) ,
        .TWEN  (1'b1   ) ,
        .TA    (7'b0   ) ,
        .TD    (12'b0  ) ,
        .TQ    (12'd0  ) ,
        .RET1N (1'b1   )
    );
    rf_sp_128 bank1(
        .CLK   (clk    ) ,
        .CEN   (~pair_we) ,
        .WEN   (~pair_we) ,
        .A     (sram_row) ,
        .D     (swap ? even_d : odd_d) ,
        .Q     (bank1_q) ,

       // fix (dont change)
        .CENY  (       ) ,
        .WENY  (       ) ,
        .AY    (       ) ,
        .DY    (       ) ,
        .EMA   (3'b0   ) ,
        .EMAW  (2'b0   ) ,
        .EMAS  (1'b0   ) ,
        .TEN   (1'b1   ) ,
        .BEN   (1'b1   ) ,
        .TCEN  (1'b1   ) ,
        .TWEN  (1'b1   ) ,
        .TA    (7'b0   ) ,
        .TD    (12'b0  ) ,
        .TQ    (12'd0  ) ,
        .RET1N (1'b1   )
    );
endmodule