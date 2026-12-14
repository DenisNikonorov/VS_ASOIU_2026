`timescale 1ns / 1ps

module game_interactive_tb;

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

    integer cmd;
    integer cmd_seq;
    integer cmd_fd;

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

    task tick;
        begin
            #5 clk = 1'b1;
            #5 clk = 1'b0;
        end
    endtask

    task write_state;
        input integer seq;
        begin
            $display("STATE %0d %0d %0d %0d %0d %0d",
                     seq, led_x, led_o, led_cursor, status, pc);
            $fflush();
        end
    endtask

    task press_button;
        input [4:0] mask;
        begin
            buttons = mask;
            #1;
            repeat (400) tick;
            buttons = 5'b00000;
            #1;
            repeat (400) tick;
        end
    endtask

    task do_reset;
        begin
            rst = 1'b1;
            buttons = 5'b00000;
            #1;
            repeat (20) tick;
            rst = 1'b0;
            repeat (800) tick;
        end
    endtask

    initial begin
        clk = 1'b0;
        rst = 1'b1;
        buttons = 5'b00000;
        cmd = 0;
        cmd_seq = 1;
        cmd_fd = $fopen("/dev/stdin", "r");

        if (cmd_fd == 0) begin
            $display("ERROR: cannot open /dev/stdin");
            $fflush();
            $finish;
        end

        #50;
        repeat (20) tick;
        rst = 1'b0;
        repeat (1000) tick;

        write_state(0);

        forever begin
            if ($fscanf(cmd_fd, "%d", cmd) == 1) begin
                case (cmd)
                    1: press_button(5'b00001);
                    2: press_button(5'b00010);
                    3: press_button(5'b00100);
                    4: press_button(5'b01000);
                    5: press_button(5'b10000);
                    6: do_reset;
                    default: begin
                        repeat (10) tick;
                    end
                endcase

                write_state(cmd_seq);
                cmd_seq = cmd_seq + 1;
            end else begin
                $finish;
            end
        end
    end

endmodule
