# UVM testbench for the systolic-array accelerator, run with Verilator (5.054 used).
#   make UVM_HOME=/path/to/uvm/src            build and run every test
#   make run TEST=accel_random_test SEED=7    run one test
UVM_HOME ?= $(CURDIR)/uvm-verilator/src
VERILATOR ?= verilator
TEST ?= accel_full_test
SEED ?= 1
COUNT ?= 200
RTL_DIR ?= ../rtl
BUILD ?= build

RTL = $(addprefix $(RTL_DIR)/,processing_element.sv systolic_array.sv controller.sv sram.sv top.sv)
TB  = tb/accel_if.sv tb/accel_pkg.sv tb/accel_sva.sv tb/tb_top.sv
SIM = $(BUILD)/Vtb_top

.PHONY: all run clean
all: $(SIM)
	@set -e; for t in accel_corner_test accel_reset_test accel_random_test accel_full_test; do \
	    $(MAKE) --no-print-directory run TEST=$$t; done

$(SIM): $(RTL) $(TB) $(wildcard tb/*.svh)
	$(VERILATOR) --binary --timing --assert --coverage-line --coverage-user -j 0 \
	    -Wno-fatal -Wno-lint -Wno-style +define+UVM_NO_DPI \
	    +incdir+$(UVM_HOME) +incdir+tb --top-module tb_top --Mdir $(BUILD) \
	    $(UVM_HOME)/uvm_pkg.sv $(RTL) $(TB)

# The UVM summary in the log decides whether the test passed.
run: $(SIM)
	@$(SIM) +UVM_TESTNAME=$(TEST) +COUNT=$(COUNT) +verilator+seed+$(SEED) \
	    +verilator+coverage+file+$(BUILD)/$(TEST)_$(SEED).dat > $(BUILD)/$(TEST)_$(SEED).log 2>&1; rc=$$?; \
	grep -E 'SCOREBOARD\]|COVERAGE\]|^UVM_(ERROR|FATAL) :' $(BUILD)/$(TEST)_$(SEED).log; \
	if [ $$rc -eq 0 ] && grep -q '^UVM_ERROR : *0$$' $(BUILD)/$(TEST)_$(SEED).log \
	    && grep -q '^UVM_FATAL : *0$$' $(BUILD)/$(TEST)_$(SEED).log; \
	then echo "PASS $(TEST) seed $(SEED)"; else echo "FAIL $(TEST) seed $(SEED), see $(BUILD)/$(TEST)_$(SEED).log"; exit 1; fi

clean:
	rm -rf $(BUILD)

# Two flat files to paste into EDA Playground (design.sv, testbench.sv)
.PHONY: playground
playground:
	@mkdir -p playground
	@(echo '`timescale 1ns/1ps'; awk 'FNR==1 {print ""} {print}' $(RTL)) > playground/design.sv
	@awk 'FNR==1 {print ""} \
	    /^ *`include "accel_/ {f=$$2; gsub(/"/, "", f); while ((getline line < ("tb/" f)) > 0) print line; print ""; next} \
	    {print}' $(TB) > playground/testbench.sv
