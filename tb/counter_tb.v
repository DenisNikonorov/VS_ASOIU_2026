`timescale 1ns / 1ps

// Тестбенч двухразрядного BCD-счётчика.
// Проверяет начальное значение 00, инкремент, декремент и переходы 00 -> 99 -> 00.
module counter_tb;

    reg clk;
    reg rst;
    reg [1:0] buttons;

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

    wire [3:0] disp_tens;
    wire [3:0] disp_units;
    wire [6:0] seg_tens;
    wire [6:0] seg_units;

    integer errors;

    cpu_core #(
        .PROGRAM_FILE("counter.bin"),
        .PROGRAM_WORDS(32)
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
        .disp_tens(disp_tens),
        .disp_units(disp_units),
        .seg_tens(seg_tens),
        .seg_units(seg_units)
    );

    always #5 clk = ~clk;

    function [6:0] seg_of;
        input [3:0] bcd;
        begin
            case (bcd)
                4'd0: seg_of = 7'b0111111;
                4'd1: seg_of = 7'b0000110;
                4'd2: seg_of = 7'b1011011;
                4'd3: seg_of = 7'b1001111;
                4'd4: seg_of = 7'b1100110;
                4'd5: seg_of = 7'b1101101;
                4'd6: seg_of = 7'b1111101;
                4'd7: seg_of = 7'b0000111;
                4'd8: seg_of = 7'b1111111;
                4'd9: seg_of = 7'b1101111;
                default: seg_of = 7'b0000000;
            endcase
        end
    endfunction

    task wait_display;
        input [3:0] exp_tens;
        input [3:0] exp_units;
        input integer timeout_cycles;
        integer i;
        reg found;
        begin
            found = 1'b0;
            for (i = 0; i < timeout_cycles; i = i + 1) begin
                @(posedge clk);
                #1;
                if ((disp_tens == exp_tens) && (disp_units == exp_units)) begin
                    found = 1'b1;
                    i = timeout_cycles;
                end
            end

            if (!found) begin
                $display("FAIL: ожидалось %0d%0d, получено %0d%0d",
                         exp_tens, exp_units, disp_tens, disp_units);
                errors = errors + 1;
            end else if ((seg_tens !== seg_of(exp_tens)) ||
                         (seg_units !== seg_of(exp_units))) begin
                $display("FAIL: неверный 7-сегментный код для %0d%0d", exp_tens, exp_units);
                errors = errors + 1;
            end else begin
                $display("OK: display = %0d%0d, seg_tens=%b seg_units=%b",
                         disp_tens, disp_units, seg_tens, seg_units);
            end
        end
    endtask

    task press_plus;
        begin
            buttons[0] = 1'b1;
            #5000;
            buttons[0] = 1'b0;
            #5000;
        end
    endtask

    task press_minus;
        begin
            buttons[1] = 1'b1;
            #5000;
            buttons[1] = 1'b0;
            #5000;
        end
    endtask

    initial begin
        $dumpfile("counter.vcd");
        $dumpvars(0, counter_tb);

        clk = 1'b0;
        rst = 1'b1;
        buttons = 2'b00;
        errors = 0;

        #50;
        rst = 1'b0;

        $display("Запуск теста BCD-счётчика...");
        wait_display(4'd0, 4'd0, 2000);

        press_plus;
        wait_display(4'd0, 4'd1, 2000);

        press_plus;
        wait_display(4'd0, 4'd2, 2000);

        press_minus;
        wait_display(4'd0, 4'd1, 2000);

        press_minus;
        wait_display(4'd0, 4'd0, 2000);

        press_minus;
        wait_display(4'd9, 4'd9, 2000);

        press_plus;
        wait_display(4'd0, 4'd0, 2000);

        if (errors == 0) begin
            $display("PASS: BCD counter test complete");
        end else begin
            $display("FAIL: обнаружено ошибок: %0d", errors);
        end

        $finish;
    end

    initial begin
        #2000000;
        $display("TIMEOUT: тест не завершился за 2 мс");
        $finish;
    end

endmodule
