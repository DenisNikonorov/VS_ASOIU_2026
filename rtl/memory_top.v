`timescale 1ns / 1ps

// Объединённая подсистема памяти: Instruction ROM + Data RAM + MMIO.
// Адреса 0x00..0x7F обслуживает RAM, 0x80..0xFF — MMIO.
module memory_top #(
    parameter DATA_WIDTH    = 16,
    parameter ADDR_WIDTH    = 8,
    parameter PROGRAM_FILE  = "game.bin",
    parameter PROGRAM_WORDS = 78
)(
    input  wire                  clk,
    input  wire                  rst,

    input  wire [ADDR_WIDTH-1:0] instr_addr,
    output wire [DATA_WIDTH-1:0] instruction,

    input  wire [ADDR_WIDTH-1:0] data_addr,
    input  wire [DATA_WIDTH-1:0] data_in,
    input  wire                  data_we,
    output wire [DATA_WIDTH-1:0] data_out,

    input  wire [4:0]            buttons,
    output wire [8:0]            led_x,
    output wire [8:0]            led_o,
    output wire [8:0]            led_cursor,
    output wire [3:0]            status,

    output wire [DATA_WIDTH-1:0] dbg_ram0,
    output wire [DATA_WIDTH-1:0] dbg_ram1,
    output wire [DATA_WIDTH-1:0] dbg_ram2
);

    localparam ADDR_MMIO_START = 8'h80;

    wire is_mmio;
    wire ram_we;
    wire mmio_we;
    wire [DATA_WIDTH-1:0] ram_data_out;
    wire [DATA_WIDTH-1:0] mmio_data_out;

    assign is_mmio = (data_addr >= ADDR_MMIO_START);
    assign ram_we  = data_we && !is_mmio;
    assign mmio_we = data_we &&  is_mmio;

    assign data_out = is_mmio ? mmio_data_out : ram_data_out;

    instruction_rom #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .PROGRAM_FILE(PROGRAM_FILE),
        .PROGRAM_WORDS(PROGRAM_WORDS)
    ) rom_inst (
        .addr(instr_addr),
        .instruction(instruction)
    );

    data_ram #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) ram_inst (
        .clk(clk),
        .we(ram_we),
        .addr(data_addr),
        .data_in(data_in),
        .data_out(ram_data_out),
        .dbg_ram0(dbg_ram0),
        .dbg_ram1(dbg_ram1),
        .dbg_ram2(dbg_ram2)
    );

    mmio #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) mmio_inst (
        .clk(clk),
        .rst(rst),
        .we(mmio_we),
        .addr(data_addr),
        .data_in(data_in),
        .data_out(mmio_data_out),
        .buttons(buttons),
        .led_x(led_x),
        .led_o(led_o),
        .led_cursor(led_cursor),
        .status(status)
    );

endmodule
