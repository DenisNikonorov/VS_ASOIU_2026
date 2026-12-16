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
      ../rtl/win_detect.v \
      ../rtl/memory_top.v \
      ../rtl/control_unit.v \
      ../rtl/cpu_core.v

TB          = ../tb/game_tb.v
INTERACTIVE = ../tb/game_interactive_tb.v
UNIT_TB     = ../tb/win_detect_tb.v

all: game

game.bin: game.asm $(ASM)
	$(PYTHON) $(ASM) game.asm -o game.bin --lst game.lst --hex game.hex

asm: game.bin

game.vvp: $(RTL) $(TB) game.bin
	$(IVERILOG) -g2012 -Wall -o game.vvp $(RTL) $(TB)

game: game.vvp
	$(VVP) game.vvp

game-log: game.vvp
	$(VVP) game.vvp > simulation.log 2>&1

game.vcd: game.vvp
	$(VVP) game.vvp

game-wave: game.vcd
	$(GTKWAVE) game.vcd waves_game.gtkw &

wave: game-wave

win_detect.vvp: ../rtl/win_detect.v $(UNIT_TB)
	$(IVERILOG) -g2012 -Wall -o win_detect.vvp ../rtl/win_detect.v $(UNIT_TB)

unit: win_detect.vvp
	@$(VVP) win_detect.vvp > unit.log 2>&1
	@grep -q "PASS" unit.log && cat unit.log || (cat unit.log; exit 1)

game_interactive.vvp: $(RTL) $(INTERACTIVE) game.bin
	$(IVERILOG) -g2012 -Wall -o game_interactive.vvp $(RTL) $(INTERACTIVE)

interactive: game.bin game_interactive.vvp
	$(PYTHON) ../tools/game_gui.py --sim-dir . --vvp $(VVP)

check: unit game-log
	@grep -q "PASS: Tic-Tac-Toe test complete" simulation.log && \
		echo "PASS: Tic-Tac-Toe test complete" && echo "PASS: simulation.log" || \
		(cat simulation.log; exit 1)

clean:
	rm -f game.vvp game.vcd simulation.log unit.log win_detect.vvp game_interactive.vvp

distclean: clean
	rm -f game.bin game.lst game.hex

.PHONY: all asm game game-log game-wave wave unit interactive check clean distclean
