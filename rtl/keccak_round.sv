module keccak_round (
    input                      clk,
    input                    rst_n,
    input                    start,
    input  wire [1599:0]  state_in,
    output      [1599:0] state_out,
    output reg                done
);
    reg  [1599:0] state;
    wire [1599:0] next_state;
    reg  [4:0]    round;
    reg           busy;
    keccak_one_round u1(
        .state_in(state),
        .round(round),
        .state_out(next_state)
    );

    always @(posedge clk or negedge rst_n)begin
        if(!rst_n)begin
            round     <= 5'b0;
            state     <=  'd0;
            busy      <= 1'd0;
            done      <= 1'd0;
        end
        else begin
            if(start && !busy)begin
                    state <= state_in;
                    busy  <= 1'd1;
                    round <= 5'd0;
                    done  <= 1'd0;
            end else if(busy) begin
                state <= next_state;
                if(round == 5'd23) begin
                    busy <= 1'd0;
                    done <= 1'd1;
                end else begin
                    round <= round + 5'd1;
                    done  <= 1'd0;
                end
            end
        end
    end
    assign state_out = done ? state : 'd0;
endmodule
