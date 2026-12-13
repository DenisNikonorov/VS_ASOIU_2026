# Ассемблер

`tools/assembler.py` — двухпроходный ассемблер для 16-битного процессора.
Он читает текстовый файл `.asm`, подставляет метки и константы и формирует
файл `.bin` с 16-битными словами в двоичном виде (по одному слову на строку),
совместимый с `$readmemb`.

## Запуск

```bash
python3 tools/assembler.py sim/counter.asm \
  -o sim/counter.bin --hex sim/counter.hex --lst sim/counter.lst
```

Параметры:

- `source` — исходный файл `.asm`;
- `-o`, `--output` — выходной `.bin` (по умолчанию `counter.bin`);
- `--hex` — необязательный выходной `.hex` (по одному слову `XXXX` на строку);
- `--lst` — необязательный листинг с адресами, машинными кодами и метками.

## Синтаксис

- Комментарии: `;` или `#` до конца строки.
- Метки: `name:` в начале строки (можно на отдельной строке или перед командой).
- Константы: `.equ NAME, VALUE` (поддерживаются десятичные, `0x...`, `0b...`).
- Регистры: `R0..R15`, регистр не чувствителен к регистру.
- Числа: десятичные, шестнадцатеричные (`0x80`), двоичные (`0b1000_0000`).

## Команды

```asm
NOP
ADD   Rd, Rs1, Rs2
SUB   Rd, Rs1, Rs2
AND   Rd, Rs1, Rs2
OR    Rd, Rs1, Rs2
XOR   Rd, Rs1, Rs2
NOT   Rd, Rs1
MOV   Rd, Rs                 ; псевдоним ADD Rd, Rs, R0
LDI   Rd, imm8
LOAD  Rd, [imm8]
STORE Rs, [imm8]
JMP   target8
BEQ   Rs1, Rs2, target4
BLTU  Rs1, Rs2, target4
BEQR  Rs1, Rs2, label
BLTUR Rs1, Rs2, label
HALT
```

`BEQ`/`BLTU` используют абсолютный 4-битный адрес (0..15).
`BEQR`/`BLTUR` используют PC-relative смещение в диапазоне `-8..+7`;
ассемблер вычисляет его как `label - (address + 1)`.

## Пример

```asm
.equ BTN,   0x80
.equ TENS,  0x81
.equ UNITS, 0x82

start:
    LDI R1, 0
    LDI R8, 99
    LOAD R3, [BTN]

check_minus:
    AND  R11, R4, R6
    BEQR R11, R0, no_minus
    STORE R1, [TENS]
    STORE R1, [UNITS]

no_minus:
    JMP start
```

## Выходные файлы

- `counter.bin` — двоичные слова для `$readmemb` (16 символов на строку).
- `counter.hex` — шестнадцатеричные слова для `$readmemh`.
- `counter.lst` — листинг: адрес, двоичный код, hex, исходная строка, метки.
