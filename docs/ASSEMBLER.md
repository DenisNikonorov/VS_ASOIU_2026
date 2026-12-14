# Ассемблер

`tools/assembler.py` — двухпроходный ассемблер для 16-битного процессора.
Он читает `.asm`, подставляет метки и константы и формирует `.bin` с 16-битными
словами в двоичном виде, совместимый с `$readmemb`.

## Запуск

```bash
python3 tools/assembler.py sim/game.asm \
  -o sim/game.bin --hex sim/game.hex --lst sim/game.lst
```

Параметры:

- `source` — исходный файл `.asm`;
- `-o`, `--output` — выходной `.bin` (по умолчанию `game.bin`);
- `--hex` — необязательный `.hex`;
- `--lst` — необязательный листинг с адресами, кодами и метками.

## Синтаксис

- Комментарии: `;` или `#` до конца строки.
- Метки: `name:` в начале строки.
- Константы: `.equ NAME, VALUE`.
- Регистры: `R0..R15`, без учёта регистра.
- Числа: десятичные, `0x...`, `0b...`.

## Команды

```asm
NOP
ADD    Rd, Rs1, Rs2
SUB    Rd, Rs1, Rs2
AND    Rd, Rs1, Rs2
OR     Rd, Rs1, Rs2
XOR    Rd, Rs1, Rs2
NOT    Rd, Rs
MOV    Rd, Rs
LDI    Rd, imm8
LOAD   Rd, [imm8]
STORE  Rs, [imm8]
JMP    target8
BEQ    Rs1, Rs2, target4
BLTU   Rs1, Rs2, target4
BEQR   Rs1, Rs2, label
BLTUR  Rs1, Rs2, label
HALT
WINDET Rd, Rs1, Rs2    ; синоним: WIN_DETECT
CELLMASK Rd, Rs
```

`NOP` кодируется как `WINDET R0, R0, R0`.

`BEQ`/`BLTU` используют абсолютный 4-битный адрес `0..15`.
`BEQR`/`BLTUR` используют PC-relative смещение `-8..+7`;
ассемблер вычисляет его как `label - (address + 1)`.

## Кастомные инструкции

```asm
WINDET  R12, R1, R2     ; R12 = {game_over, draw, o_win, x_win}
CELLMASK R9, R3         ; R9 = 1 << R3
```

`CELLMASK` не может писать в `R0`: такая кодировка совпала бы с `JMP`.
Для `rs > 8` аппаратное значение `CELLMASK` равно нулю.

## Пример

```asm
.equ BTN,    0x80
.equ LED_X,  0x81
.equ LED_O,  0x82
.equ LED_CUR,0x83
.equ STATUS, 0x84

start:
    LDI R1, 0
    LDI R2, 0
    LDI R7, 0
    LDI R8, 0

update:
    ADD R3, R7, R7
    ADD R3, R3, R7
    ADD R3, R3, R8
    CELLMASK R9, R3
    STORE R1, [LED_X]
    STORE R2, [LED_O]
    STORE R9, [LED_CUR]
    JMP update
```

## Выходные файлы

- `game.bin` — двоичные слова для `$readmemb` (16 символов на строку);
- `game.hex` — шестнадцатеричные слова;
- `game.lst` — адрес, двоичный код, hex, исходная строка, метки.
