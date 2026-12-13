# Курсовая работа по дисциплине ВС АСОИУ 2026

**Задание:** №18 из пула на оценку «4». Двухразрядный десятичный счётчик (00–99).

## Что реализовано

- 16-битное процессорное ядро на Verilog с гарвардской архитектурой.
- Собственная система команд с регистровым файлом на 16 регистров, `R0 = 0`.
- MMIO-периферия:
  - `0x80` — кнопки: `bit0` = `+1`, `bit1` = `-1`;
  - `0x81` — BCD десятков;
  - `0x82` — BCD единиц.
- Двухступенчатая синхронизация кнопок и программное определение фронта нажатия.
- Программа счётчика на собственном ассемблере.
- Двухпроходный ассемблер на Python (`tools/assembler.py`).
- 7-сегментная индикация (active-high, порядок сегментов `gfedcba`).
- Автоматический тестбенч с проверкой переходов `00 → 01 → 02 → 01 → 00 → 99 → 00`.

## Структура проекта

```text
rtl/
  alu.v
  register_file.v
  program_counter.v
  instruction_rom.v
  data_ram.v
  mmio.v
  seven_seg_decoder.v
  memory_top.v
  control_unit.v
  cpu_core.v
tb/
  counter_tb.v
tools/
  assembler.py
sim/
  counter.asm
  counter.bin
  counter.hex
  counter.lst
  counter.vcd
  simulation.log
  Makefile
  waves_counter.gtkw
docs/
  ISA.md
  ASSEMBLER.md
```

## Запуск

```bash
cd sim
make asm          # собрать counter.asm -> counter.bin/counter.hex/counter.lst
make counter      # запустить симуляцию
make counter-log  # сохранить лог в simulation.log
make counter-wave # открыть временные диаграммы в GTKWave
make check        # запустить и проверить наличие PASS в логе
```

Ожидаемый результат:

```text
OK: display = 00
OK: display = 01
OK: display = 02
OK: display = 01
OK: display = 00
OK: display = 99
OK: display = 00
PASS: BCD counter test complete
```

## Ассемблер

```bash
python3 tools/assembler.py sim/counter.asm \
  -o sim/counter.bin --hex sim/counter.hex --lst sim/counter.lst
```

Поддерживаются метки, директивы `.equ`, комментарии `;`/`#`, псевдоним `MOV` и
PC-relative переходы `BEQR`/`BLTUR`. Подробное описание — в `docs/ASSEMBLER.md`.

## Примечание

Адреса `0x00..0x7F` относятся к RAM, `0x80..0xFF` — к MMIO.
