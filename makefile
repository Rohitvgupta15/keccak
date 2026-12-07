VCS = vcs -full64 -sverilog -debug_access+all

# ---------------- file lists ----------------
STEP_RTL  = rtl/keccak_theta.sv \
            rtl/keccak_rho.sv \
            rtl/keccak_pi.sv \
            rtl/keccak_chi.sv \
            rtl/keccak_iota.sv
ROUND_RTL = $(STEP_RTL) rtl/keccak_one_round.sv rtl/keccak_round.sv

.PHONY: rtl sim clean \
        keccak_theta keccak_rho keccak_pi keccak_chi keccak_iota \
        keccak_one_round keccak_round message_padding keccak_sponge

# ---------------- unit testbenches (tb/tb_<module>.sv) ----------------
# single-file steps: make keccak_theta / keccak_rho / keccak_pi / keccak_chi / keccak_iota
keccak_theta keccak_rho keccak_pi keccak_chi keccak_iota :
	$(VCS) rtl/$@.sv tb/tb_$@.sv -o simv ; ./simv

keccak_one_round :
	$(VCS) $(STEP_RTL) rtl/keccak_one_round.sv tb/tb_keccak_one_round.sv -o simv ; ./simv

keccak_round :
	$(VCS) $(ROUND_RTL) tb/tb_keccak_round.sv -o simv ; ./simv

message_padding :
	$(VCS) -kdb rtl/message_padding.sv tb/tb_message_padding.sv -o simv ; ./simv


ifeq ($(firstword $(MAKECMDGOALS)),keccak_sponge)
  MSG_BITS := $(word 2,$(MAKECMDGOALS))
endif

# Step 2: make treats "88" as a target name, so add an empty rule for it
ifneq ($(MSG_BITS),)
  $(MSG_BITS) :
	@true
  SIM_ARGS := +MSG_BITS=$(MSG_BITS)
endif

# Step 3: compile, then run simv with the length (if one was given)
keccak_sponge :
	$(VCS) $(ROUND_RTL) rtl/message_padding.sv rtl/keccak_sponge.sv tb/tb_keccak_sponge.sv -o simv
	./simv $(SIM_ARGS)

make msg_gen :
	python3 scripts/make_msg.py --file scripts/msg.txt
clean :
	rm -rf *.vcd *.fsdb *.log simv *.key csrc *.daidir simv.vdb vcs
