`timescale 1ns / 1ps

// Верхний уровень процессорного ядра.
// Соединяет PC, ROM, IR, регистровый файл, АЛУ, RAM, MMIO и управляющий автомат.
module cpu_core #(
    parameter DATA_WIDTH     = 16,
    parameter ADDR_WIDTH     = 8,
    parameter REG_ADDR_WIDTH = 4,
    parameter PROGRAM_FILE   = "game.bin",
    parameter PROGRAM_WORDS  = 128
)(
    input  wire                    clk,
    input  wire                    rst,
    input  wire [4:0]              buttons,

    // Отладочные выходы для тестбенча и временных диаграмм.
    output wire [ADDR_WIDTH-1:0]   pc_out,
    output wire [DATA_WIDTH-1:0]   ir_out,
    output wire [DATA_WIDTH-1:0]   alu_result_out,
    output wire                    zero_out,
    output wire                    less_out,
    output wire [1:0]              state_out,
    output wire                    halted,
    output wire [DATA_WIDTH-1:0]   dbg_ram0,
    output wire [DATA_WIDTH-1:0]   dbg_ram1,
    output wire [DATA_WIDTH-1:0]   dbg_ram2,

    // Интерфейс игрового поля.
    output wire [8:0]              led_x,
    output wire [8:0]              led_o,
    output wire [8:0]              led_cursor,
    output wire [3:0]              status
);

    // Коды операций (должны совпадать с control_unit.v).
    localparam OP_WINDET = 4'h0;
    localparam OP_ADD    = 4'h1;
    localparam OP_SUB    = 4'h2;
    localparam OP_AND    = 4'h3;
    localparam OP_OR     = 4'h4;
    localparam OP_XOR    = 4'h5;
    localparam OP_NOT    = 4'h6;
    localparam OP_LDI    = 4'h7;
    localparam OP_LOAD   = 4'h8;
    localparam OP_STORE  = 4'h9;
    localparam OP_JMP    = 4'hA;
    localparam OP_BEQ    = 4'hB;
    localparam OP_BLTU   = 4'hC;
    localparam OP_HALT   = 4'hD;
    localparam OP_BEQR   = 4'hE;
    localparam OP_BLTUR  = 4'hF;

    // Внутренние шины.
    wire [DATA_WIDTH-1:0] instr;
    wire [ADDR_WIDTH-1:0] pc;

    reg  [DATA_WIDTH-1:0] ir;

    wire [DATA_WIDTH-1:0] rf_rdata1;
    wire [DATA_WIDTH-1:0] rf_rdata2;
    wire [DATA_WIDTH-1:0] alu_result;
    wire [DATA_WIDTH-1:0] mem_data_out;
    wire [DATA_WIDTH-1:0] write_data;
    wire [DATA_WIDTH-1:0] alu_b;
    wire [DATA_WIDTH-1:0] win_result;
    wire [DATA_WIDTH-1:0] cellmask_result;
    wire [3:0]            win_status;

    wire zero;
    wire less;
    wire branch_taken;
    wire [2:0] alu_op;

    wire reg_write;
    wire mem_write;
    wire mem_to_reg;
    wire pc_inc;
    wire pc_load_cu;
    wire pc_load;
    wire ir_write;
    wire halt;
    wire win_detect_en;
    wire cellmask_en;

    wire [1:0] state;

    // Поля текущей команды.
    wire [3:0] opcode = ir[15:12];

    // CELLMASK: opcode JMP с ненулевым полем rd в битах [11:8].
    wire custom_cellmask = (opcode == OP_JMP) && (ir[11:8] != 4'h0);

    // Выбор адресов чтения регистрового файла зависит от формата команды.
    wire [3:0] rf_raddr1;
    wire [3:0] rf_raddr2;

    wire [ADDR_WIDTH-1:0] data_addr;
    wire [ADDR_WIDTH-1:0] pc_target;
    wire [ADDR_WIDTH-1:0] branch_offset;

    // Для команд перехода и STORE первый операнд находится в поле [11:8].
    assign rf_raddr1 = ((opcode == OP_BEQ)  || (opcode == OP_BLTU)  ||
                        (opcode == OP_BEQR) || (opcode == OP_BLTUR) ||
                        (opcode == OP_STORE))
                       ? ir[11:8] : ir[7:4];

    // Для команд ветвления второй операнд находится в поле [7:4],
    // для R-команд — в поле [3:0].
    assign rf_raddr2 = ((opcode == OP_BEQ)  || (opcode == OP_BLTU) ||
                        (opcode == OP_BEQR) || (opcode == OP_BLTUR))
                       ? ir[7:4] : ir[3:0];

    // Для LDI на вход B АЛУ подаётся 8-битный иммедиат.
    assign alu_b = (opcode == OP_LDI)
                   ? {{(DATA_WIDTH-8){1'b0}}, ir[7:0]}
                   : rf_rdata2;

    // Адрес RAM/MMIO для LOAD/STORE — прямой 8-битный иммедиат.
    assign data_addr = ir[7:0];

    // Знаковое расширение 4-битного смещения для BEQR/BLTUR.
    assign branch_offset = {{(ADDR_WIDTH-4){ir[3]}}, ir[3:0]};

    // JMP использует абсолютный 8-битный адрес, BEQR/BLTUR — PC-relative
    // смещение, старые BEQ/BLTU — абсолютный 4-битный адрес.
    assign pc_target = (opcode == OP_JMP)
                       ? ir[7:0]
                       : ((opcode == OP_BEQR) || (opcode == OP_BLTUR))
                         ? (pc + branch_offset)
                         : {{(ADDR_WIDTH-4){1'b0}}, ir[3:0]};

    // Условие перехода. Проверяется здесь, а не внутри Control Unit,
    // чтобы разорвать комбинационную петлю через АЛУ и флаги.
    assign branch_taken = ((opcode == OP_BEQ)  || (opcode == OP_BEQR))  ? zero :
                          ((opcode == OP_BLTU) || (opcode == OP_BLTUR)) ? less : 1'b0;

    // Для JMP переход безусловный, для условных — по флагу.
    assign pc_load = pc_load_cu && ((opcode == OP_JMP) ? 1'b1 : branch_taken);

    // Результат WINDET: младшие 4 бита — статус.
    assign win_result = {{(DATA_WIDTH-4){1'b0}}, win_status};

    // CELLMASK: 1 << rs для клеток 0..8, иначе 0.
    assign cellmask_result = (rf_rdata1[3:0] <= 4'd8)
                             ? ({{(DATA_WIDTH-1){1'b0}}, 1'b1} << rf_rdata1[3:0])
                             : {DATA_WIDTH{1'b0}};

    // Что записываем в регистровый файл.
    assign write_data = win_detect_en ? win_result :
                        cellmask_en   ? cellmask_result :
                        mem_to_reg    ? mem_data_out :
                                        alu_result;

    // Регистровый файл.
    register_file #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(REG_ADDR_WIDTH)
    ) rf_inst (
        .clk(clk),
        .rst(rst),
        .we(reg_write),
        .read_addr1(rf_raddr1),
        .read_addr2(rf_raddr2),
        .write_addr(ir[11:8]),
        .write_data(write_data),
        .read_data1(rf_rdata1),
        .read_data2(rf_rdata2)
    );

    // АЛУ.
    alu #(
        .DATA_WIDTH(DATA_WIDTH)
    ) alu_inst (
        .a(rf_rdata1),
        .b(alu_b),
        .alu_op(alu_op),
        .result(alu_result),
        .zero(zero),
        .less(less)
    );

    // Параллельный детектор выигрышных линий.
    win_detect #(
        .DATA_WIDTH(DATA_WIDTH)
    ) win_detect_inst (
        .x_mask(rf_rdata1[8:0]),
        .o_mask(rf_rdata2[8:0]),
        .status(win_status)
    );

    // Подсистема памяти и MMIO.
    memory_top #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .PROGRAM_FILE(PROGRAM_FILE),
        .PROGRAM_WORDS(PROGRAM_WORDS)
    ) mem_inst (
        .clk(clk),
        .rst(rst),
        .instr_addr(pc),
        .instruction(instr),
        .data_addr(data_addr),
        .data_in(rf_rdata1),
        .data_we(mem_write),
        .data_out(mem_data_out),
        .buttons(buttons),
        .led_x(led_x),
        .led_o(led_o),
        .led_cursor(led_cursor),
        .status(status),
        .dbg_ram0(dbg_ram0),
        .dbg_ram1(dbg_ram1),
        .dbg_ram2(dbg_ram2)
    );

    // Счётчик команд.
    program_counter #(
        .ADDR_WIDTH(ADDR_WIDTH)
    ) pc_inst (
        .clk(clk),
        .rst(rst),
        .inc(pc_inc),
        .load(pc_load),
        .halt(halt),
        .target(pc_target),
        .pc(pc)
    );

    // Управляющий автомат.
    control_unit #(
        .OPCODE_WIDTH(4)
    ) cu_inst (
        .clk(clk),
        .rst(rst),
        .opcode(opcode),
        .custom_cellmask(custom_cellmask),
        .state(state),
        .reg_write(reg_write),
        .mem_write(mem_write),
        .mem_to_reg(mem_to_reg),
        .alu_op(alu_op),
        .pc_inc(pc_inc),
        .pc_load(pc_load_cu),
        .ir_write(ir_write),
        .halt(halt),
        .win_detect_en(win_detect_en),
        .cellmask_en(cellmask_en)
    );

    // Регистр команд: захватывает слово из ROM на стадии FETCH.
    always @(posedge clk) begin
        if (rst) begin
            ir <= {DATA_WIDTH{1'b0}};
        end else if (ir_write) begin
            ir <= instr;
        end
    end

    assign pc_out         = pc;
    assign ir_out         = ir;
    assign alu_result_out = alu_result;
    assign zero_out       = zero;
    assign less_out       = less;
    assign state_out      = state;
    assign halted         = halt;

endmodule
