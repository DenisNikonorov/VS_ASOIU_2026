.equ BTN,    0x80
.equ LED_X,  0x81
.equ LED_O,  0x82
.equ LED_CUR,0x83
.equ STATUS, 0x84

start:
    LDI R1, 0
    LDI R2, 0
    LDI R4, 0
    LDI R7, 0
    LDI R8, 0
    LDI R12, 0
    LDI R13, 0
    LDI R14, 1
    LDI R15, 3
    LOAD R5, [BTN]
    JMP update_display

main_loop:
    LOAD R6, [BTN]
    NOT R10, R5
    AND R10, R6, R10
    MOV R5, R6
    BEQR R13, R0, game_active
    JMP game_over_handler

game_active:
    AND R11, R10, R14
    BEQR R11, R0, after_up
    BEQR R7, R0, after_up
    SUB R7, R7, R14
after_up:
    LDI R11, 2
    AND R11, R10, R11
    BEQR R11, R0, after_down
    LDI R11, 2
    BLTUR R7, R11, down_move
    JMP after_down
down_move:
    ADD R7, R7, R14
after_down:
    LDI R11, 4
    AND R11, R10, R11
    BEQR R11, R0, after_left
    BEQR R8, R0, after_left
    SUB R8, R8, R14
after_left:
    LDI R11, 8
    AND R11, R10, R11
    BEQR R11, R0, after_right
    LDI R11, 2
    BLTUR R8, R11, right_move
    JMP after_right
right_move:
    ADD R8, R8, R14
after_right:
    LDI R11, 16
    AND R11, R10, R11
    BEQR R11, R0, after_set
    JMP do_set
after_set:
    JMP update_display

game_over_handler:
    LDI R11, 16
    AND R11, R10, R11
    BEQR R11, R0, game_over_update
    JMP start
game_over_update:
    JMP update_display

do_set:
    ADD R3, R7, R7
    ADD R3, R3, R7
    ADD R3, R3, R8
    CELLMASK R9, R3
    OR R10, R1, R2
    AND R10, R10, R9
    BEQR R10, R0, place_mark
    JMP update_display
place_mark:
    BEQR R4, R0, place_x
    OR R2, R2, R9
    LDI R4, 0
    JMP check_end
place_x:
    OR R1, R1, R9
    LDI R4, 1
check_end:
    WINDET R12, R1, R2
    BEQR R12, R0, end_update
    LDI R13, 1
    JMP update_display
end_update:
    JMP update_display

update_display:
    ADD R3, R7, R7
    ADD R3, R3, R7
    ADD R3, R3, R8
    CELLMASK R9, R3
    STORE R1, [LED_X]
    STORE R2, [LED_O]
    STORE R9, [LED_CUR]
    STORE R12, [STATUS]
    JMP main_loop
