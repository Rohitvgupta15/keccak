module tb_keccak;

reg  [1599:0] state_in;
reg  [4:0]    round;
wire [1599:0] state_out;

keccak_iota q1(
    state_in,
    round,
    state_out
);

integer l,m;
    initial begin
        state_in = 1600'h9f9f9f9f9f9f9f9f20202020202020201d1d1d1d1d1d1d1da3a3a3a3a3a3a3a33939393939393939e4e4e4e4e4e4e4e4a3a3a3a3a3a3a3a3d7d7d7d7d7d7d7d720202020202020209393939393939393bebebebebebebebee2e2e2e2e2e2e2e2828282828282828218181818181818184f4f4f4f4f4f4f4fe8e8e8e8e8e8e8e8888888888888888860606060606060609c9c9c9c9c9c9c9c7474747474747474a6a6a6a6a6a6a6a69c9c9c9c9c9c9c9c4747474747474747d6d6d6d6d6d6d6d62121212121212121;        
        round = 32'd0;
        #10;
        #10;

         for(l = 0; l < 5; l = l + 1) begin
            for(m = 0; m < 5; m = m + 1) begin
                $display("in[%0d][%0d] = %h",l,m,q1.out[l][m]);
            end
        end
    
        $display("input = %h",state_in);
        $display("output = %h",state_out);
        $finish;
    end

endmodule
