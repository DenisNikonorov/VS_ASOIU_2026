`timescale 1ns / 1ps

// Память команд (Instruction ROM).
// Прошивка загружается из файла PROGRAM_FILE функцией $readmemb.
// Чтение асинхронное: код команды доступен в том же такте.
module instruction_rom #(
    parameter DATA_WIDTH    = 16,
    parameter ADDR_WIDTH    = 8,
    parameter PROGRAM_FILE  = "counter.bin",
    parameter PROGRAM_WORDS = 32
)(
    input  wire [ADDR_WIDTH-1:0] addr,
    output wire [DATA_WIDTH-1:0] instruction
);

    reg [DATA_WIDTH-1:0] rom [0:(1<<ADDR_WIDTH)-1];
    integer i;

    initial begin
        // Незанятые ячейки должны быть определены, иначе на шине команды будет X.
        for (i = 0; i < (1<<ADDR_WIDTH); i = i + 1) begin
            rom[i] = {DATA_WIDTH{1'b0}};
        end
        $readmemb(PROGRAM_FILE, rom, 0, PROGRAM_WORDS-1);
    end

    assign instruction = rom[addr];

endmodule
