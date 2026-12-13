IVERILOG ?= iverilog
VVP      ?= vvp
GTKWAVE  ?= gtkwave

# Входные числа для цели run. Можно переопределить:
#   make run A=1071 B=462
A ?= 48
B ?= 18

RTL = ../rtl/alu.v \
      ../rtl/register_file.v \
      ../rtl/program_counter.v \
      ../rtl/instruction_rom.v \
      ../rtl/data_ram.v \
      ../rtl/memory_top.v \
      ../rtl/control_unit.v \
      ../rtl/cpu_core.v

TB = ../tb/cpu_tb.v

all: sim

cpu.vvp: $(RTL) $(TB)
	$(IVERILOG) -g2012 -o cpu.vvp $(RTL) $(TB)

# Запуск с данными из data.bin (по умолчанию 48 и 18).
sim: cpu.vvp
	$(VVP) cpu.vvp

# Запуск с произвольными числами из командной строки.
run: cpu.vvp
	$(VVP) cpu.vvp +A=$(A) +B=$(B)

# Сохранить лог симуляции в файл simulation.log.
log: cpu.vvp
	$(VVP) cpu.vvp > simulation.log 2>&1

# Открыть временные диаграммы в GTKWave.
wave: cpu.vcd
	$(GTKWAVE) cpu.vcd waves.gtkw &

cpu.vcd: cpu.vvp
	$(VVP) cpu.vvp

clean:
	rm -f cpu.vvp cpu.vcd

.PHONY: all sim run log wave clean
