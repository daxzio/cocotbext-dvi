# tests/test_rgb2dvi on the Verilog-2001 translation of rgb2dvi (tests/rtl/rgb2dvi_verilog) and
# behavioural Verilog models of the Xilinx primitives, so it needs neither GHDL nor UNISIM.
SIM?=icarus
TOPLEVEL_LANG=verilog
PROJ_HOME?=../..
WORK_BASE?=../..

TOPLEVEL = rgb2dvi
MODULE = test_dut

RTL = ${PROJ_HOME}/tests/rtl/rgb2dvi_verilog
UNISIM_V = ${PROJ_HOME}/tests/rtl/unisim_verilog

VERILOG_SOURCES+=\
    ${RTL}/SyncAsync.v \
    ${RTL}/SyncAsyncReset.v \
    ${RTL}/TMDS_Encoder.v \
    ${RTL}/OutputSERDES.v \
    ${RTL}/ClockGen.v \
    ${RTL}/rgb2dvi.v \
    ${UNISIM_V}/buffers.v \
    ${UNISIM_V}/bufr.v \
    ${UNISIM_V}/oserdese1.v \
    ${UNISIM_V}/mmcme2_adv.v \
    ${UNISIM_V}/plle2_adv.v

COCOTB_SOURCES =

GENERICS ?= \
	kGenerateSerialClk=0 \
	kClkRange=2

include ${WORK_BASE}/rtlflo/cocotb_helper.mak

# cocotb_helper.mak turns GENERICS into simulator options for Icarus and Verilator, not xezim.
ifeq ($(SIM),xezim)
SIM_ARGS += $(addprefix -g, $(GENERICS))
endif
