module keccak_pi (
    input  wire [1599:0] state_in,
    output wire [1599:0] state_out
);
    wire [63:0] in  [0:4][0:4];
    wire [63:0] out [0:4][0:4];

    genvar i, j;
    generate
        for (i = 0; i < 5; i = i + 1) begin : gen_unpack_x
            for (j = 0; j < 5; j = j + 1) begin : gen_unpack_y
                assign in[i][j]  = state_in[(i + 5*j)*64 +: 64];
                assign out[j][(i*2 + j*3) %5] = in[i][j];
                assign state_out[(i + 5*j)*64 +: 64] = out[i][j];
            end
        end
    endgenerate
endmodule
