module tb_keccak;

reg  [1599:0] state_in;
wire [1599:0] state_out;

keccak_pi q1(
    state_in,
    state_out
);

integer l,m;
    initial begin
        state_in = 1600'he8e8e8e8e8e8e8e8e4e4e4e4e4e4e4e4e8e8e8e8e8e8e8e81d1d1d1d1d1d1d1d8e8e8e8e8e8e8e8ea3a3a3a3a3a3a3a39c9c9c9c9c9c9c9ca3a3a3a3a3a3a3a39c9c9c9c9c9c9c9c000000000000000000000000000000008e8e8e8e8e8e8e8e2727272727272727939393939393939300000000000000000000000000000000a3a3a3a3a3a3a3a339393939393939394e4e4e4e4e4e4e4e0000000000000000000000000000000074747474747474743939393939393939c9c9c9c9c9c9c9c90000000000000000;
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
