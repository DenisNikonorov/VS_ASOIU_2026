`timescale 1ns / 1ps

// Память данных (Data RAM).
// В проекте счётчика RAM используется как обычная рабочая память;
// начальное содержимое нулевое. Запись синхронная, чтение асинхронное.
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

    initial begin
        for (i = 0; i < (1<<ADDR_WIDTH); i = i + 1) begin
            ram[i] = {DATA_WIDTH{1'b0}};
        end
    end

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
