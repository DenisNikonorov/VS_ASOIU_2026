`timescale 1ns / 1ps

module win_detect_tb;

    reg  [8:0] x_mask;
    reg  [8:0] o_mask;
    wire [3:0] status;

    integer errors;

    win_detect dut (
        .x_mask(x_mask),
        .o_mask(o_mask),
        .status(status)
    );

    task check_x;
        input [8:0] mask;
        begin
            x_mask = mask;
            o_mask = 9'd0;
            #1;
            if (status !== 4'b1001) begin
                $display("FAIL: X win mask %03x -> status %b", mask, status);
                errors = errors + 1;
            end
        end
    endtask

    task check_o;
        input [8:0] mask;
        begin
            x_mask = 9'd0;
            o_mask = mask;
            #1;
            if (status !== 4'b1010) begin
                $display("FAIL: O win mask %03x -> status %b", mask, status);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        x_mask = 9'd0;
        o_mask = 9'd0;
        errors = 0;

        check_x(9'h007);
        check_x(9'h038);
        check_x(9'h1C0);
        check_x(9'h049);
        check_x(9'h092);
        check_x(9'h124);
        check_x(9'h111);
        check_x(9'h054);

        check_o(9'h007);
        check_o(9'h038);
        check_o(9'h1C0);
        check_o(9'h049);
        check_o(9'h092);
        check_o(9'h124);
        check_o(9'h111);
        check_o(9'h054);

        x_mask = 9'h163;
        o_mask = 9'h09C;
        #1;
        if (status !== 4'b1100) begin
            $display("FAIL: draw -> status %b", status);
            errors = errors + 1;
        end

        x_mask = 9'h001;
        o_mask = 9'h002;
        #1;
        if (status !== 4'b0000) begin
            $display("FAIL: no win -> status %b", status);
            errors = errors + 1;
        end

        if (errors == 0) begin
            $display("PASS: win_detect test complete");
        end else begin
            $display("FAIL: win_detect errors = %0d", errors);
        end

        $finish;
    end

endmodule
