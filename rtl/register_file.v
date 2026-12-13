`timescale 1ns / 1ps

// Регистровый файл: 16 регистров по 16 бит.
// Два асинхронных порта чтения и один синхронный порт записи.
// Регистр R0 аппаратно равен нулю, запись в него игнорируется.
module register_file #(
    parameter DATA_WIDTH = 16,
    parameter ADDR_WIDTH = 4
)(
    input  wire                  clk,
    input  wire                  rst,
    input  wire                  we,
    input  wire [ADDR_WIDTH-1:0] read_addr1,
    input  wire [ADDR_WIDTH-1:0] read_addr2,
    input  wire [ADDR_WIDTH-1:0] write_addr,
    input  wire [DATA_WIDTH-1:0] write_data,
    output wire [DATA_WIDTH-1:0] read_data1,
    output wire [DATA_WIDTH-1:0] read_data2
);

    reg [DATA_WIDTH-1:0] regs [0:(1<<ADDR_WIDTH)-1];
    integer i;

    // Синхронный сброс и синхронная запись.
    always @(posedge clk) begin
        if (rst) begin
            for (i = 0; i < (1<<ADDR_WIDTH); i = i + 1) begin
                regs[i] <= {DATA_WIDTH{1'b0}};
            end
        end else if (we && (write_addr != {ADDR_WIDTH{1'b0}})) begin
            regs[write_addr] <= write_data;
        end
    end

    // Асинхронное чтение. R0 всегда читается как ноль.
    assign read_data1 = (read_addr1 == {ADDR_WIDTH{1'b0}}) ? {DATA_WIDTH{1'b0}} : regs[read_addr1];
    assign read_data2 = (read_addr2 == {ADDR_WIDTH{1'b0}}) ? {DATA_WIDTH{1'b0}} : regs[read_addr2];

endmodule
