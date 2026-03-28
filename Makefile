SIM ?= icarus
TOPLEVEL_LANG ?= verilog

# Include all RTL files
VERILOG_SOURCES += $(PWD)/rtl/processing_element.sv
VERILOG_SOURCES += $(PWD)/rtl/systolic_array.sv
VERILOG_SOURCES += $(PWD)/rtl/controller.sv
VERILOG_SOURCES += $(PWD)/rtl/sram.sv
VERILOG_SOURCES += $(PWD)/rtl/top.sv

# Set the TOPLEVEL to 'top'
TOPLEVEL = top
MODULE = tests.test_top

include $(shell cocotb-config --makefiles)/Makefile.sim