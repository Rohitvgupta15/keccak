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
        keccak_one_round keccak_round message_padding keccak_sponge keccak_core core_vectors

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


ifneq ($(filter keccak_absorb keccak_absorb_hashing,$(firstword $(MAKECMDGOALS))),)
  MSG_BITS := $(word 2,$(MAKECMDGOALS))
endif

# Step 2: make treats "88" as a target name, so add an empty rule for it
ifneq ($(MSG_BITS),)
  $(MSG_BITS) :
	@true
  SIM_ARGS := +MSG_BITS=$(MSG_BITS)
endif

# Step 3: compile, then run simv with the length (if one was given)
keccak_absorb :
	$(VCS) $(ROUND_RTL) rtl/message_padding.sv rtl/keccak_absorb.sv tb/tb_keccak_absorb.sv -o simv
	./simv $(SIM_ARGS)

keccak_absorb_hashing :
	$(VCS) $(ROUND_RTL) rtl/message_padding.sv rtl/keccak_absorb_hashing.sv tb/tb_keccak_absorb_hashing.sv -o simv
	./simv $(SIM_ARGS)

sampleNTT :
	$(VCS) -timescale=1ns/1ps +define+ARM_UD_MODEL $(ROUND_RTL) rtl/message_padding.sv rtl/keccak_absorb.sv macros/rf_sp_128.v rtl/sampleNTT.sv tb/tb_sampleNTT.sv -o simv
	./simv $(SIM_ARGS)
keccak_core :
	$(VCS) -timescale=1ns/1ps +incdir+tb $(ROUND_RTL) rtl/keccak_core.sv tb/tb_keccak_core.sv -o simv
	./simv

# regenerate tb/keccak_core_vectors.svh (golden values from hashlib)
core_vectors :
	python3 scripts/gen_core_vectors.py

msg_gen :
	python3 scripts/make_msg.py --file scripts/msg.txt
clean :
	rm -rf *.vcd *.fsdb *.log simv *.key csrc *.daidir simv.vdb vcs
