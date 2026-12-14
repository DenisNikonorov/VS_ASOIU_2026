`timescale 1ns / 1ps

// MMIO-периферия игры «Крестики-нолики».
// 0x80 — чтение кнопок: bit0 Up, bit1 Down, bit2 Left, bit3 Right, bit4 Set;
// 0x81 — маска X (9 бит, запись/чтение);
// 0x82 — маска O (9 бит, запись/чтение);
// 0x83 — маска курсора (9 бит, запись/чтение);
// 0x84 — статус {game_over, draw, o_win, x_win}.
module mmio #(
    parameter DATA_WIDTH = 16,
    parameter ADDR_WIDTH = 8
)(
    input  wire                    clk,
    input  wire                    rst,
    input  wire                    we,
    input  wire [ADDR_WIDTH-1:0]   addr,
    input  wire [DATA_WIDTH-1:0]   data_in,
    output wire [DATA_WIDTH-1:0]   data_out,

    input  wire [4:0]              buttons,
    output wire [8:0]              led_x,
    output wire [8:0]              led_o,
    output wire [8:0]              led_cursor,
    output wire [3:0]              status
);

    localparam ADDR_BUTTONS = 8'h80;
    localparam ADDR_X       = 8'h81;
    localparam ADDR_O       = 8'h82;
    localparam ADDR_CURSOR  = 8'h83;
    localparam ADDR_STATUS  = 8'h84;

    reg [8:0] x_mask;
    reg [8:0] o_mask;
    reg [8:0] cursor_mask;
    reg [3:0] status_reg;

    // Двухступенчатый синхронизатор кнопок.
    reg [4:0] btn_meta;
    reg [4:0] btn_sync;

    always @(posedge clk) begin
        if (rst) begin
            btn_meta   <= 5'b00000;
            btn_sync   <= 5'b00000;
            x_mask     <= 9'd0;
            o_mask     <= 9'd0;
            cursor_mask <= 9'd0;
            status_reg <= 4'd0;
        end else begin
            btn_meta <= buttons;
            btn_sync <= btn_meta;

            if (we) begin
                case (addr)
                    ADDR_X: begin
                        x_mask <= data_in[8:0];
                    end
                    ADDR_O: begin
                        o_mask <= data_in[8:0];
                    end
                    ADDR_CURSOR: begin
                        cursor_mask <= data_in[8:0];
                    end
                    ADDR_STATUS: begin
                        status_reg <= data_in[3:0];
                    end
                    default: begin
                        // Запись в остальные адреса игнорируется.
                    end
                endcase
            end
        end
    end

    assign data_out = (addr == ADDR_BUTTONS) ? {{(DATA_WIDTH-5){1'b0}}, btn_sync} :
                      (addr == ADDR_X)       ? {{(DATA_WIDTH-9){1'b0}}, x_mask} :
                      (addr == ADDR_O)       ? {{(DATA_WIDTH-9){1'b0}}, o_mask} :
                      (addr == ADDR_CURSOR)  ? {{(DATA_WIDTH-9){1'b0}}, cursor_mask} :
                      (addr == ADDR_STATUS)  ? {{(DATA_WIDTH-4){1'b0}}, status_reg} :
                                               {DATA_WIDTH{1'b0}};

    assign led_x      = x_mask;
    assign led_o      = o_mask;
    assign led_cursor = cursor_mask;
    assign status     = status_reg;

endmodule
