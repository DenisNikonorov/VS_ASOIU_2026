`timescale 1ns / 1ps

// MMIO-периферия счётчика.
// 0x80 — чтение кнопок: bit0 = +1, bit1 = -1;
// 0x81 — BCD десятков (запись/чтение);
// 0x82 — BCD единиц (запись/чтение).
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

    input  wire [1:0]              buttons,
    output wire [3:0]              disp_tens,
    output wire [3:0]              disp_units
);

    localparam ADDR_BUTTONS = 8'h80;
    localparam ADDR_TENS    = 8'h81;
    localparam ADDR_UNITS   = 8'h82;

    reg [3:0] tens;
    reg [3:0] units;

    // Двухступенчатый синхронизатор кнопок.
    reg [1:0] btn_meta;
    reg [1:0] btn_sync;

    always @(posedge clk) begin
        if (rst) begin
            btn_meta <= 2'b00;
            btn_sync <= 2'b00;
            tens     <= 4'd0;
            units    <= 4'd0;
        end else begin
            btn_meta <= buttons;
            btn_sync <= btn_meta;

            if (we) begin
                case (addr)
                    ADDR_TENS: begin
                        if (data_in[3:0] <= 4'd9) begin
                            tens <= data_in[3:0];
                        end
                    end
                    ADDR_UNITS: begin
                        if (data_in[3:0] <= 4'd9) begin
                            units <= data_in[3:0];
                        end
                    end
                    default: begin
                        // Запись в остальные адреса игнорируется.
                    end
                endcase
            end
        end
    end

    assign data_out = (addr == ADDR_BUTTONS) ? {{(DATA_WIDTH-2){1'b0}}, btn_sync} :
                      (addr == ADDR_TENS)    ? {{(DATA_WIDTH-4){1'b0}}, tens}     :
                      (addr == ADDR_UNITS)   ? {{(DATA_WIDTH-4){1'b0}}, units}    :
                                               {DATA_WIDTH{1'b0}};

    assign disp_tens  = tens;
    assign disp_units = units;

endmodule
