`timescale 1ns / 1ps

// Объединённая подсистема памяти: Instruction ROM + Data RAM.
module memory_top #(
    parameter DATA_WIDTH = 16,
    parameter ADDR_WIDTH = 8
)(
    input  wire                  clk,

    input  wire [ADDR_WIDTH-1:0] instr_addr,
    output wire [DATA_WIDTH-1:0] instruction,

    input  wire [ADDR_WIDTH-1:0] data_addr,
    input  wire [DATA_WIDTH-1:0] data_in,
    input  wire                  data_we,
    output wire [DATA_WIDTH-1:0] data_out,

    output wire [DATA_WIDTH-1:0] dbg_ram0,
    output wire [DATA_WIDTH-1:0] dbg_ram1,
    output wire [DATA_WIDTH-1:0] dbg_ram2
);

    instruction_rom #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) rom_inst (
        .addr(instr_addr),
        .instruction(instruction)
    );

    data_ram #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) ram_inst (
        .clk(clk),
        .we(data_we),
        .addr(data_addr),
        .data_in(data_in),
        .data_out(data_out),
        .dbg_ram0(dbg_ram0),
        .dbg_ram1(dbg_ram1),
        .dbg_ram2(dbg_ram2)
    );

endmodule
