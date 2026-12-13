; Двухразрядный десятичный счётчик 00..99.
; Кнопка +1 подключена к биту 0 порта 0x80,
; кнопка -1 — к биту 1 порта 0x80.
; BCD десятков выводится в 0x81, единиц — в 0x82.

.equ BTN,   0x80
.equ TENS,  0x81
.equ UNITS, 0x82

start:
    LDI R1, 0
    LDI R2, 0
    LDI R5, 1
    LDI R6, 2
    LDI R7, 10
    LDI R8, 99
    JMP update_display

main_loop:
    LOAD R3, [BTN]
    NOT R4, R2
    AND R4, R3, R4
    AND R11, R4, R5
    BEQR R11, R0, check_minus
    BEQR R1, R8, inc_wrap
    ADD R1, R1, R5
    JMP check_minus

inc_wrap:
    LDI R1, 0

check_minus:
    AND R11, R4, R6
    BEQR R11, R0, no_minus
    BEQR R1, R0, dec_wrap
    SUB R1, R1, R5
    JMP no_minus

dec_wrap:
    LDI R1, 99

no_minus:
    MOV R2, R3

update_display:
    LDI R9, 0
    MOV R10, R1

bcd_loop:
    BLTUR R10, R7, bcd_done
    SUB R10, R10, R7
    ADD R9, R9, R5
    JMP bcd_loop

bcd_done:
    STORE R9, [TENS]
    STORE R10, [UNITS]
    JMP main_loop
