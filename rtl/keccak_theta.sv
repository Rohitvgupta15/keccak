module keccak_theta (
    input  wire [1599:0] state_in,
    output wire [1599:0] state_out
);
    wire [63:0] in  [0:4][0:4];
    wire [63:0] c   [0:4];
    wire [63:0] d   [0:4];
    wire [63:0] out [0:4][0:4];

    function automatic [63:0] one_bit_rotate;
        input [63:0] lane;
        begin
            one_bit_rotate = {lane[62:0], lane[63]};
        end
    endfunction

    genvar i, j;
    generate
        // 1. Unpack 1600-bit state into 5x5 64-bit lanes (A[x][y] = A[i][j])
        for (i = 0; i < 5; i = i + 1) begin : gen_unpack_x
            for (j = 0; j < 5; j = j + 1) begin : gen_unpack_y
                assign in[i][j] = state_in[(i + j*5)*64 +: 64];
            end
        end

        // 2. Column parity C[x]
        for (i = 0; i < 5; i = i + 1) begin : gen_c
            assign c[i] = in[i][0] ^ in[i][1] ^ in[i][2] ^ in[i][3] ^ in[i][4];
        end

        // 3. Theta effect D[x]
        for (i = 0; i < 5; i = i + 1) begin : gen_d
            assign d[i] = c[(i == 0) ? 4 : (i - 1)] ^ one_bit_rotate(c[(i + 1) % 5]);
        end

        // 4. XOR D[x] into each lane and repack into 1600-bit output
        for (i = 0; i < 5; i = i + 1) begin : gen_pack_x
            for (j = 0; j < 5; j = j + 1) begin : gen_pack_y
                assign out[i][j] = in[i][j] ^ d[i];
                assign state_out[(i + j*5)*64 +: 64] = out[i][j];
            end
        end
    endgenerate
endmodule
