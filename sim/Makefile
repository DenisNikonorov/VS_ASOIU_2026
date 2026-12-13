IVERILOG ?= iverilog
VVP      ?= vvp
GTKWAVE  ?= gtkwave
PYTHON   ?= python3

ASM = ../tools/assembler.py

RTL = ../rtl/alu.v \
      ../rtl/register_file.v \
      ../rtl/program_counter.v \
      ../rtl/instruction_rom.v \
      ../rtl/data_ram.v \
      ../rtl/mmio.v \
      ../rtl/seven_seg_decoder.v \
      ../rtl/memory_top.v \
      ../rtl/control_unit.v \
      ../rtl/cpu_core.v

TB = ../tb/counter_tb.v

all: counter

counter.bin: counter.asm $(ASM)
	$(PYTHON) $(ASM) counter.asm -o counter.bin --lst counter.lst --hex counter.hex

asm: counter.bin

counter.vvp: $(RTL) $(TB) counter.bin
	$(IVERILOG) -g2012 -Wall -o counter.vvp $(RTL) $(TB)

counter: counter.vvp
	$(VVP) counter.vvp

counter-log: counter.vvp
	$(VVP) counter.vvp > simulation.log 2>&1

counter.vcd: counter.vvp
	$(VVP) counter.vvp

counter-wave: counter.vcd
	$(GTKWAVE) counter.vcd waves_counter.gtkw &

wave: counter-wave

check: counter-log
	@grep -q "PASS" simulation.log && echo "PASS: simulation.log" || (cat simulation.log; exit 1)

clean:
	rm -f counter.vvp counter.vcd simulation.log

distclean: clean
	rm -f counter.bin counter.lst counter.hex

.PHONY: all asm counter counter-log counter-wave wave check clean distclean
