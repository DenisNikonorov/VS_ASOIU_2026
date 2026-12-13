`timescale 1ns / 1ps

// Тестбенч процессора: автоматически подаёт clk/rst, запускает программу
// и проверяет результат в RAM[2]. Ожидаемый НОД вычисляется функцией gcd_func.
module cpu_tb;

    reg clk;
    reg rst;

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

    reg [15:0] expected;

    // Проверяемый процессор.
    cpu_core dut (
        .clk(clk),
        .rst(rst),
        .pc_out(pc),
        .ir_out(ir),
        .alu_result_out(alu_result),
        .zero_out(zero),
        .less_out(less),
        .state_out(state),
        .halted(halted),
        .dbg_ram0(ram0),
        .dbg_ram1(ram1),
        .dbg_ram2(ram2)
    );

    // Тактовый сигнал: период 10 нс.
    always #5 clk = ~clk;

    // Эталонный алгоритм Евклида для автоматической проверки.
    function [15:0] gcd_func;
        input [15:0] a;
        input [15:0] b;
        reg [15:0] x;
        reg [15:0] y;
        reg [15:0] t;
        begin
            x = a;
            y = b;
            while (y != 0) begin
                t = x % y;
                x = y;
                y = t;
            end
            gcd_func = x;
        end
    endfunction

    initial begin
        $dumpfile("cpu.vcd");
        $dumpvars(0, cpu_tb);

        clk = 0;
        rst = 1;

        // Удерживаем сброс несколько тактов.
        #15;
        rst = 0;

        $display("Запуск программы вычисления НОД...");

        // Ждём, пока процессор не выполнит HALT.
        wait (halted);
        #20;

        expected = gcd_func(ram0, ram1);

        $display("Входные данные: A = %0d, B = %0d", ram0, ram1);
        $display("Результат RAM[2] = %0d, ожидается %0d", ram2, expected);

        if (ram2 == expected) begin
            $display("PASS: GCD(%0d, %0d) = %0d", ram0, ram1, ram2);
        end else begin
            $display("FAIL: неверный результат");
        end

        $finish;
    end

    // Защита от бесконечного ожидания.
    initial begin
        #100000;
        $display("TIMEOUT: сигнал halted не был выставлен");
        $finish;
    end

endmodule
