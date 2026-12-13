`timescale 1ns / 1ps

// Память команд (Instruction ROM).
// Прошивка загружается из program.bin функцией $readmemb.
// Чтение асинхронное: код команды доступен в том же такте.
module instruction_rom #(
    parameter DATA_WIDTH = 16,
    parameter ADDR_WIDTH = 8
)(
    input  wire [ADDR_WIDTH-1:0] addr,
    output wire [DATA_WIDTH-1:0] instruction
);

    reg [DATA_WIDTH-1:0] rom [0:(1<<ADDR_WIDTH)-1];

    initial begin
        // Программа занимает адреса 0..13 (14 команд).
        $readmemb("program.bin", rom, 0, 13);
    end

    assign instruction = rom[addr];

endmodule
