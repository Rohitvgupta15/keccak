module tb_keccak;

reg  [1599:0] state_in;
wire [1599:0] state_out;

keccak_rho q1(
    state_in,
    state_out
);

integer l,m;
    initial begin
        state_in = 1600'ha3a3a3a3a3a3a3a3e4e4e4e4e4e4e4e447474747474747474747474747474747a3a3a3a3a3a3a3a3a3a3a3a3a3a3a3a3e4e4e4e4e4e4e4e44747474747474747e4e4e4e4e4e4e4e4000000000000000000000000000000004747474747474747e4e4e4e4e4e4e4e4e4e4e4e4e4e4e4e4000000000000000000000000000000004747474747474747e4e4e4e4e4e4e4e4e4e4e4e4e4e4e4e4000000000000000000000000000000004747474747474747e4e4e4e4e4e4e4e4e4e4e4e4e4e4e4e40000000000000000;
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
