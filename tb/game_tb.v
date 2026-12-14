`timescale 1ns / 1ps

module game_tb;

    reg clk;
    reg rst;
    reg [4:0] buttons;

    wire [7:0]  pc;
    wire [15:0] ir;
    wire [15:0] alu_result;
    wire        zero;
    wire        less;
    wire [1:0]  state;
    wire        halted;
    wire [15:0] ram0;
    wire [15:0] ram1;
    wire [15:0] ram2;

    wire [8:0] led_x;
    wire [8:0] led_o;
    wire [8:0] led_cursor;
    wire [3:0] status;

    integer errors;

    cpu_core #(
        .PROGRAM_FILE("game.bin"),
        .PROGRAM_WORDS(78)
    ) dut (
        .clk(clk),
        .rst(rst),
        .buttons(buttons),
        .pc_out(pc),
        .ir_out(ir),
        .alu_result_out(alu_result),
        .zero_out(zero),
        .less_out(less),
        .state_out(state),
        .halted(halted),
        .dbg_ram0(ram0),
        .dbg_ram1(ram1),
        .dbg_ram2(ram2),
        .led_x(led_x),
        .led_o(led_o),
        .led_cursor(led_cursor),
        .status(status)
    );

    always #5 clk = ~clk;

    task press_button;
        input [4:0] mask;
        begin
            buttons = mask;
            repeat (400) @(posedge clk);
            buttons = 5'b00000;
            repeat (400) @(posedge clk);
        end
    endtask

    task press_up;
        begin
            press_button(5'b00001);
        end
    endtask

    task press_down;
        begin
            press_button(5'b00010);
        end
    endtask

    task press_left;
        begin
            press_button(5'b00100);
        end
    endtask

    task press_right;
        begin
            press_button(5'b01000);
        end
    endtask

    task press_set;
        begin
            press_button(5'b10000);
        end
    endtask

    task wait_state;
        input [8:0] exp_x;
        input [8:0] exp_o;
        input [8:0] exp_cursor;
        input [3:0] exp_status;
        integer i;
        reg found;
        begin
            found = 1'b0;
            for (i = 0; i < 2000; i = i + 1) begin
                @(posedge clk);
                #1;
                if ((led_x == exp_x) && (led_o == exp_o) &&
                    (led_cursor == exp_cursor) && (status == exp_status)) begin
                    found = 1'b1;
                    i = 2000;
                end
            end
            if (!found) begin
                $display("FAIL: expected X=%03x O=%03x C=%03x S=%b, got X=%03x O=%03x C=%03x S=%b",
                         exp_x, exp_o, exp_cursor, exp_status,
                         led_x, led_o, led_cursor, status);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        $dumpfile("game.vcd");
        $dumpvars(0, game_tb);

        clk = 1'b0;
        rst = 1'b1;
        buttons = 5'b00000;
        errors = 0;

        #50;
        rst = 1'b0;

        $display("Start Tic-Tac-Toe test...");
        wait_state(9'h000, 9'h000, 9'h001, 4'b0000);

        press_set;
        wait_state(9'h001, 9'h000, 9'h001, 4'b0000);

        press_set;
        wait_state(9'h001, 9'h000, 9'h001, 4'b0000);

        press_right;
        wait_state(9'h001, 9'h000, 9'h002, 4'b0000);
        press_set;
        wait_state(9'h001, 9'h002, 9'h002, 4'b0000);

        press_down;
        press_left;
        wait_state(9'h001, 9'h002, 9'h008, 4'b0000);
        press_set;
        wait_state(9'h009, 9'h002, 9'h008, 4'b0000);

        press_right;
        press_right;
        wait_state(9'h009, 9'h002, 9'h020, 4'b0000);
        press_set;
        wait_state(9'h009, 9'h022, 9'h020, 4'b0000);

        press_down;
        press_left;
        press_left;
        wait_state(9'h009, 9'h022, 9'h040, 4'b0000);
        press_set;
        wait_state(9'h049, 9'h022, 9'h040, 4'b1001);

        press_set;
        wait_state(9'h000, 9'h000, 9'h001, 4'b0000);

        press_set;
        wait_state(9'h001, 9'h000, 9'h001, 4'b0000);
        press_down;
        press_right;
        press_set;
        wait_state(9'h001, 9'h010, 9'h010, 4'b0000);

        press_down;
        press_right;
        press_set;
        wait_state(9'h101, 9'h010, 9'h100, 4'b0000);

        press_up;
        press_up;
        press_set;
        wait_state(9'h101, 9'h014, 9'h004, 4'b0000);

        press_down;
        press_down;
        press_left;
        press_left;
        press_set;
        wait_state(9'h141, 9'h014, 9'h040, 4'b0000);

        press_up;
        press_set;
        wait_state(9'h141, 9'h01C, 9'h008, 4'b0000);

        press_right;
        press_right;
        press_set;
        wait_state(9'h161, 9'h01C, 9'h020, 4'b0000);

        press_down;
        press_left;
        press_set;
        wait_state(9'h161, 9'h09C, 9'h080, 4'b0000);

        press_up;
        press_up;
        press_set;
        wait_state(9'h163, 9'h09C, 9'h002, 4'b1100);

        if (errors == 0) begin
            $display("PASS: Tic-Tac-Toe test complete");
        end else begin
            $display("FAIL: errors = %0d", errors);
        end

        $finish;
    end

    initial begin
        #2000000;
        $display("TIMEOUT: test did not finish");
        $finish;
    end

endmodule
