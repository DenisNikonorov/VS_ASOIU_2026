`timescale 1ns / 1ps

// Память данных (Data RAM).
// Начальные данные загружаются из data.bin функцией $readmemb.
// Для удобства проверки значения RAM[0] и RAM[1] можно переопределить
// плюс-аргументами симулятора: +A=48 +B=18.
module data_ram #(
    parameter DATA_WIDTH = 16,
    parameter ADDR_WIDTH = 8
)(
    input  wire                  clk,
    input  wire                  we,
    input  wire [ADDR_WIDTH-1:0] addr,
    input  wire [DATA_WIDTH-1:0] data_in,
    output wire [DATA_WIDTH-1:0] data_out,
    output wire [DATA_WIDTH-1:0] dbg_ram0,
    output wire [DATA_WIDTH-1:0] dbg_ram1,
    output wire [DATA_WIDTH-1:0] dbg_ram2
);

    reg [DATA_WIDTH-1:0] ram [0:(1<<ADDR_WIDTH)-1];
    integer i;
    integer a_arg;
    integer b_arg;

    initial begin
        // Сначала обнуляем всю память, затем загружаем data.bin.
        for (i = 0; i < (1<<ADDR_WIDTH); i = i + 1) begin
            ram[i] = {DATA_WIDTH{1'b0}};
        end
        // В data.bin две строки: RAM[0] = A, RAM[1] = B.
        $readmemb("data.bin", ram, 0, 1);

        // Необязательное переопределение входных данных из командной строки.
        if ($value$plusargs("A=%d", a_arg)) begin
            ram[0] = a_arg;
        end
        if ($value$plusargs("B=%d", b_arg)) begin
            ram[1] = b_arg;
        end
    end

    // Запись строго синхронная, чтение асинхронное.
    always @(posedge clk) begin
        if (we) begin
            ram[addr] <= data_in;
        end
    end

    assign data_out = ram[addr];

    // Отладочные выходы для тестбенча и временных диаграмм.
    assign dbg_ram0 = ram[0];
    assign dbg_ram1 = ram[1];
    assign dbg_ram2 = ram[2];

endmodule
