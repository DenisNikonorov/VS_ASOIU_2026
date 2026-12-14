`timescale 1ns / 1ps

// Параллельная проверка всех выигрышных линий крестиков-ноликов.
// Маски X и O — 9-битные, биты соответствуют клеткам:
//   0 1 2
//   3 4 5
//   6 7 8
module win_detect #(
    parameter DATA_WIDTH = 16
)(
    input  wire [8:0] x_mask,
    input  wire [8:0] o_mask,
    output reg  [3:0] status
);

    localparam [8:0] ROW0 = 9'h007;
    localparam [8:0] ROW1 = 9'h038;
    localparam [8:0] ROW2 = 9'h1C0;
    localparam [8:0] COL0 = 9'h049;
    localparam [8:0] COL1 = 9'h092;
    localparam [8:0] COL2 = 9'h124;
    localparam [8:0] DIAG0 = 9'h111;
    localparam [8:0] DIAG1 = 9'h054;
    localparam [8:0] FULL  = 9'h1FF;

    wire x_win;
    wire o_win;
    wire board_full;
    wire draw;

    assign x_win = ((x_mask & ROW0) == ROW0) ||
                   ((x_mask & ROW1) == ROW1) ||
                   ((x_mask & ROW2) == ROW2) ||
                   ((x_mask & COL0) == COL0) ||
                   ((x_mask & COL1) == COL1) ||
                   ((x_mask & COL2) == COL2) ||
                   ((x_mask & DIAG0) == DIAG0) ||
                   ((x_mask & DIAG1) == DIAG1);

    assign o_win = ((o_mask & ROW0) == ROW0) ||
                   ((o_mask & ROW1) == ROW1) ||
                   ((o_mask & ROW2) == ROW2) ||
                   ((o_mask & COL0) == COL0) ||
                   ((o_mask & COL1) == COL1) ||
                   ((o_mask & COL2) == COL2) ||
                   ((o_mask & DIAG0) == DIAG0) ||
                   ((o_mask & DIAG1) == DIAG1);

    assign board_full = ((x_mask | o_mask) & FULL) == FULL;
    assign draw = board_full && !x_win && !o_win;

    always @(*) begin
        status[0] = x_win;
        status[1] = o_win;
        status[2] = draw;
        status[3] = x_win | o_win | draw;
    end

endmodule
