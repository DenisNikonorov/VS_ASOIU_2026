`timescale 1ns / 1ps

// Арифметико-логическое устройство.
// Комбинационная схема: результат зависит только от входных операндов и кода операции.
module alu #(
    parameter DATA_WIDTH = 16
)(
    input  wire [DATA_WIDTH-1:0] a,
    input  wire [DATA_WIDTH-1:0] b,
    input  wire [2:0]            alu_op,
    output reg  [DATA_WIDTH-1:0] result,
    output wire                  zero,
    output wire                  less
);

    // Коды операций АЛУ
    localparam ALU_ADD    = 3'b000;
    localparam ALU_SUB    = 3'b001;
    localparam ALU_AND    = 3'b010;
    localparam ALU_OR     = 3'b011;
    localparam ALU_XOR    = 3'b100;
    localparam ALU_NOT    = 3'b101;
    localparam ALU_PASS_A = 3'b110;
    localparam ALU_PASS_B = 3'b111;

    always @(*) begin
        // Значение по умолчанию защищает от защёлок при синтезе.
        result = {DATA_WIDTH{1'b0}};

        case (alu_op)
            ALU_ADD:    result = a + b;
            ALU_SUB:    result = a - b;
            ALU_AND:    result = a & b;
            ALU_OR:     result = a | b;
            ALU_XOR:    result = a ^ b;
            ALU_NOT:    result = ~a;
            ALU_PASS_A: result = a;
            ALU_PASS_B: result = b;
            default:    result = {DATA_WIDTH{1'b0}};
        endcase
    end

    // Флаг нуля результата.
    assign zero = (result == {DATA_WIDTH{1'b0}});

    // Флаг "меньше" для беззнаковых чисел (используется командой BLTU).
    assign less = (a < b);

endmodule
