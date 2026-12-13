`timescale 1ns / 1ps

// Счётчик команд (Program Counter).
// inc  = 1: PC <- PC + 1 (стадия FETCH)
// load = 1: PC <- target  (переход JMP/BEQ/BLTU)
// halt = 1: PC заморожен (состояние HALTED)
module program_counter #(
    parameter ADDR_WIDTH = 8
)(
    input  wire                  clk,
    input  wire                  rst,
    input  wire                  inc,
    input  wire                  load,
    input  wire                  halt,
    input  wire [ADDR_WIDTH-1:0] target,
    output reg  [ADDR_WIDTH-1:0] pc
);

    always @(posedge clk) begin
        if (rst) begin
            pc <= {ADDR_WIDTH{1'b0}};
        end else if (!halt) begin
            if (load) begin
                pc <= target;
            end else if (inc) begin
                pc <= pc + 1'b1;
            end
        end
    end

endmodule
