module keccak_one_round (
    input  wire [1599:0] state_in,
    input  wire    [4:0] round,
    output wire [1599:0] state_out
);
    wire [1599:0] theta_out;
    wire [1599:0] rho_out;
    wire [1599:0] pi_out;
    wire [1599:0] chi_out;
 
        keccak_theta theta(
            .state_in(state_in),
            .state_out(theta_out)
        );
        keccak_rho rho(
            .state_in(theta_out),
            .state_out(rho_out)
        );
        keccak_pi pi(
            .state_in(rho_out),
            .state_out(pi_out)
        );
        keccak_chi chi(
            .state_in(pi_out),
            .state_out(chi_out)
        );
        keccak_iota iota(
            .state_in(chi_out),
            .round(round),
            .state_out(state_out)
        );

endmodule
