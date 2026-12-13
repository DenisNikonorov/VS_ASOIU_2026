`timescale 1ns / 1ps

// Управляющий автомат (Control Unit) на жёсткой логике.
// Машинный цикл: FETCH -> DECODE -> EXECUTE -> FETCH.
// При выполнении HALT автомат переходит в состояние HALTED и остаётся в нём.
module control_unit #(
    parameter OPCODE_WIDTH = 4
)(
    input  wire                    clk,
    input  wire                    rst,
    input  wire [OPCODE_WIDTH-1:0] opcode,

    output reg  [1:0]              state,
    output reg                     reg_write,
    output reg                     mem_write,
    output reg                     mem_to_reg,
    output reg  [2:0]              alu_op,
    output reg                     pc_inc,
    output reg                     pc_load,
    output reg                     ir_write,
    output reg                     halt
);

    // Состояния конечного автомата.
    localparam S_FETCH   = 2'd0;
    localparam S_DECODE  = 2'd1;
    localparam S_EXECUTE = 2'd2;
    localparam S_HALTED  = 2'd3;

    // Коды операций (должны совпадать с cpu_core.v).
    localparam OP_NOP   = 4'h0;
    localparam OP_ADD   = 4'h1;
    localparam OP_SUB   = 4'h2;
    localparam OP_AND   = 4'h3;
    localparam OP_OR    = 4'h4;
    localparam OP_XOR   = 4'h5;
    localparam OP_NOT   = 4'h6;
    localparam OP_LDI   = 4'h7;
    localparam OP_LOAD  = 4'h8;
    localparam OP_STORE = 4'h9;
    localparam OP_JMP   = 4'hA;
    localparam OP_BEQ   = 4'hB;
    localparam OP_BLTU  = 4'hC;
    localparam OP_HALT  = 4'hD;
    localparam OP_BEQR  = 4'hE;
    localparam OP_BLTUR = 4'hF;

    // Коды операций АЛУ (должны совпадать с alu.v).
    localparam ALU_ADD    = 3'b000;
    localparam ALU_SUB    = 3'b001;
    localparam ALU_AND    = 3'b010;
    localparam ALU_OR     = 3'b011;
    localparam ALU_XOR    = 3'b100;
    localparam ALU_NOT    = 3'b101;
    localparam ALU_PASS_A = 3'b110;
    localparam ALU_PASS_B = 3'b111;

    // Регистр состояний (синхронный сброс).
    always @(posedge clk) begin
        if (rst) begin
            state <= S_FETCH;
        end else begin
            case (state)
                S_FETCH: begin
                    state <= S_DECODE;
                end
                S_DECODE: begin
                    state <= S_EXECUTE;
                end
                S_EXECUTE: begin
                    if (opcode == OP_HALT) begin
                        state <= S_HALTED;
                    end else begin
                        state <= S_FETCH;
                    end
                end
                S_HALTED: begin
                    state <= S_HALTED;
                end
                default: begin
                    state <= S_FETCH;
                end
            endcase
        end
    end

    // Комбинационная логика управляющих сигналов.
    always @(*) begin
        // Значения по умолчанию защищают от защёлок.
        reg_write  = 1'b0;
        mem_write  = 1'b0;
        mem_to_reg = 1'b0;
        alu_op     = ALU_ADD;
        pc_inc     = 1'b0;
        pc_load    = 1'b0;
        ir_write   = 1'b0;
        halt       = 1'b0;

        case (state)
            S_FETCH: begin
                // Читаем команду из ROM и переходим к следующей.
                ir_write = 1'b1;
                pc_inc   = 1'b1;
            end

            S_DECODE: begin
                // Команда уже в IR, управляющие сигналы пока не активны.
            end

            S_EXECUTE: begin
                case (opcode)
                    OP_ADD: begin
                        alu_op    = ALU_ADD;
                        reg_write = 1'b1;
                    end
                    OP_SUB: begin
                        alu_op    = ALU_SUB;
                        reg_write = 1'b1;
                    end
                    OP_AND: begin
                        alu_op    = ALU_AND;
                        reg_write = 1'b1;
                    end
                    OP_OR: begin
                        alu_op    = ALU_OR;
                        reg_write = 1'b1;
                    end
                    OP_XOR: begin
                        alu_op    = ALU_XOR;
                        reg_write = 1'b1;
                    end
                    OP_NOT: begin
                        alu_op    = ALU_NOT;
                        reg_write = 1'b1;
                    end
                    OP_LDI: begin
                        // Иммедиат проходит через АЛУ в режиме PASS_B.
                        alu_op    = ALU_PASS_B;
                        reg_write = 1'b1;
                    end
                    OP_LOAD: begin
                        // В регистр записываются данные из RAM.
                        mem_to_reg = 1'b1;
                        reg_write  = 1'b1;
                    end
                    OP_STORE: begin
                        // Данные из регистра записываются в RAM.
                        mem_write = 1'b1;
                    end
                    OP_JMP: begin
                        pc_load = 1'b1;
                    end
                    OP_BEQ: begin
                        // Сравнение R1 - R2. Условие перехода проверяется
                        // в cpu_core по флагу zero, чтобы не было
                        // комбинационной петли Control Unit -> ALU -> Control Unit.
                        alu_op  = ALU_SUB;
                        pc_load = 1'b1;
                    end
                    OP_BLTU: begin
                        // Сравнение беззнаковое. Условие перехода проверяется
                        // в cpu_core по флагу less.
                        alu_op  = ALU_SUB;
                        pc_load = 1'b1;
                    end
                    OP_BEQR: begin
                        // PC-relative переход, условие проверяется в cpu_core.
                        alu_op  = ALU_SUB;
                        pc_load = 1'b1;
                    end
                    OP_BLTUR: begin
                        // PC-relative беззнаковое сравнение.
                        alu_op  = ALU_SUB;
                        pc_load = 1'b1;
                    end
                    OP_HALT: begin
                        // Ничего не делаем; на следующем такте перейдём в HALTED.
                    end
                    OP_NOP: begin
                        // Пустая операция.
                    end
                    default: begin
                        // Неизвестный код операции ведёт себя как NOP.
                    end
                endcase
            end

            S_HALTED: begin
                halt = 1'b1;
            end

            default: begin
                // Значения по умолчанию уже установлены.
            end
        endcase
    end

endmodule
