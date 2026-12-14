# Курсовая работа по дисциплине ВС АСОИУ 2026

**Задание:** №12 из пула на оценку «5». Крестики-нолики на 16-битном процессоре.

## Что реализовано

- 16-битное процессорное ядро на Verilog с гарвардской архитектурой.
- Собственная система команд, 16 регистров, `R0 = 0`.
- Кастомная инструкция `WINDET` (`WIN_DETECT`) — параллельная проверка всех 8 выигрышных линий за один такт.
- Кастомная инструкция `CELLMASK` — быстрое получение маски клетки по индексу.
- MMIO-периферия для джойстика и поля 3×3.
- Двухступенчатая синхронизация кнопок и программное определение фронта нажатия.
- Прошивка игры на собственном ассемблере.
- Двухпроходный ассемблер на Python (`tools/assembler.py`).
- Автоматические тестбенчи для `WINDET` и полных партий.
- Интерактивный режим: браузерный интерфейс на `localhost`, который управляет реальной Verilog-симуляцией.

## Структура проекта

```text
rtl/
  alu.v
  register_file.v
  program_counter.v
  instruction_rom.v
  data_ram.v
  mmio.v
  win_detect.v
  memory_top.v
  control_unit.v
  cpu_core.v
tb/
  game_tb.v
  game_interactive_tb.v
  win_detect_tb.v
tools/
  assembler.py
  game_server.py
sim/
  game.asm
  Makefile
  waves_game.gtkw
web/
  index.html
  app.js
  style.css
docs/
  ISA.md
  ASSEMBLER.md
  GAME.md
```

## Запуск

```bash
cd sim
make asm          # game.asm -> game.bin/game.hex/game.lst
make check        # unit-тест WINDET + автоматические партии
make game         # только консольная симуляция
make game-wave    # временные диаграммы в GTKWave
```

## Интерактивная игра

```bash
cd sim
make interactive
```

Открыть `http://127.0.0.1:8000`. Сервер сам запускает `vvp`, а браузер отправляет
нажатия в `tb/game_interactive_tb.v` и рисует `led_x`, `led_o`,
`led_cursor`, `status` из процессора.

Управление:

- стрелки — движение курсора;
- `Set` / `Enter` / `Space` — поставить X или O;
- `Set` после победы или ничьей — начать новую партию;
- `R` или кнопка «Сброс игры» — сбросить игру;
- «Перезапустить симуляцию» — перезапустить `vvp`, если что-то пошло не так.

## MMIO

| Адрес | Назначение |
|-------|------------|
| `0x80` | Кнопки: `bit0` Up, `bit1` Down, `bit2` Left, `bit3` Right, `bit4` Set |
| `0x81` | Маска X, 9 бит |
| `0x82` | Маска O, 9 бит |
| `0x83` | Маска курсора, 9 бит |
| `0x84` | Статус `{game_over, draw, o_win, x_win}` |

Нумерация клеток:

```text
0 1 2
3 4 5
6 7 8
```

## Проверка

Ожидаемый результат:

```text
PASS: win_detect test complete
PASS: Tic-Tac-Toe test complete
PASS: simulation.log
```

`make check` проверяет:

- все 8 линий для X и O;
- ничью;
- занятую клетку;
- победу X;
- сброс после победы;
- полную ничейную партию.

## Ассемблер

```bash
python3 tools/assembler.py sim/game.asm \
  -o sim/game.bin --hex sim/game.hex --lst sim/game.lst
```

Поддерживаются метки, `.equ`, комментарии `;`/`#`, `MOV`, PC-relative переходы
`BEQR`/`BLTUR` и кастомные `WINDET`/`CELLMASK`. Подробности — в `docs/`.
