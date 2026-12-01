`timescale 1ns / 1ps

module rv32i_core (
    input  wire        clk,
    input  wire        rst,
    output wire [31:0] imem_addr,
    input  wire [31:0] imem_rdata,
    output wire [31:0] dmem_addr,
    output wire [31:0] dmem_wdata,
    output wire        dmem_we,
    output wire [2:0]  dmem_funct3,
    input  wire [31:0] dmem_rdata,
    output wire [2:0]  state_dbg
);

    reg  [31:0] pc;
    reg  [31:0] pc_fetch_reg;
    reg  [31:0] pc_plus4_reg;
    reg  [31:0] ir_reg;
    reg  [31:0] rs1_reg;
    reg  [31:0] rs2_reg;
    reg  [31:0] imm_reg;
    reg  [31:0] alu_out_reg;
    reg  [31:0] mdr_reg;

    wire        pc_write, ir_write, reg_write, mem_write;
    wire [1:0]  alu_src_a, wb_sel, pc_sel;
    wire        alu_src_b;
    wire [3:0]  alu_ctrl;
    wire        alu_zero, alu_lt, alu_ltu;

    wire [6:0] opcode = ir_reg[6:0];
    wire [4:0] rd     = ir_reg[11:7];
    wire [2:0] funct3 = ir_reg[14:12];
    wire [4:0] rs1    = ir_reg[19:15];
    wire [4:0] rs2    = ir_reg[24:20];
    wire [6:0] funct7 = ir_reg[31:25];

    wire [31:0] pc_plus4      = pc + 32'd4;
    wire [31:0] branch_target = pc_fetch_reg + imm_reg;
    wire [31:0] alu_result;
    wire [31:0] jalr_target   = {alu_result[31:1], 1'b0};

    wire [31:0] next_pc = (pc_sel == 2'b00) ? pc_plus4 :
                          (pc_sel == 2'b01) ? branch_target :
                                              jalr_target;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            pc           <= 32'd0;
            pc_fetch_reg <= 32'd0;
            pc_plus4_reg <= 32'd0;
            ir_reg       <= 32'h00000013; // NOP
        end else begin
            if (pc_write)
                pc <= next_pc;
            if (ir_write) begin
                ir_reg       <= imem_rdata;
                pc_fetch_reg <= pc;
                pc_plus4_reg <= pc_plus4;
            end
        end
    end

    assign imem_addr = pc;

    wire [31:0] rf_rd1, rf_rd2, imm_val;
    wire [31:0] wb_data = (wb_sel == 2'b00) ? alu_out_reg :
                          (wb_sel == 2'b01) ? mdr_reg :
                                              pc_plus4_reg;

    regfile u_regfile (
        .clk (clk),
        .we  (reg_write),
        .rs1 (rs1),
        .rs2 (rs2),
        .rd  (rd),
        .wd  (wb_data),
        .rd1 (rf_rd1),
        .rd2 (rf_rd2)
    );

    imm_gen u_imm_gen (
        .instr   (ir_reg),
        .imm_out (imm_val)
    );

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            rs1_reg <= 32'd0;
            rs2_reg <= 32'd0;
            imm_reg <= 32'd0;
        end else begin
            rs1_reg <= rf_rd1;
            rs2_reg <= rf_rd2;
            imm_reg <= imm_val;
        end
    end

    wire [31:0] alu_in_a = (alu_src_a == 2'b00) ? rs1_reg :
                           (alu_src_a == 2'b01) ? pc_fetch_reg :
                                                  32'd0;
    wire [31:0] alu_in_b = (alu_src_b == 1'b0)  ? rs2_reg : imm_reg;

    alu u_alu (
        .a        (alu_in_a),
        .b        (alu_in_b),
        .alu_ctrl (alu_ctrl),
        .result   (alu_result),
        .zero     (alu_zero),
        .lt       (alu_lt),
        .ltu      (alu_ltu)
    );

    always @(posedge clk or posedge rst) begin
        if (rst)
            alu_out_reg <= 32'd0;
        else
            alu_out_reg <= alu_result;
    end

    assign dmem_addr   = alu_out_reg;
    assign dmem_wdata  = rs2_reg;
    assign dmem_we     = mem_write;
    assign dmem_funct3 = funct3;

    always @(posedge clk or posedge rst) begin
        if (rst)
            mdr_reg <= 32'd0;
        else
            mdr_reg <= dmem_rdata;
    end

    control_fsm u_control_fsm (
        .clk       (clk),
        .rst       (rst),
        .opcode    (opcode),
        .funct3    (funct3),
        .funct7    (funct7),
        .alu_zero  (alu_zero),
        .alu_lt    (alu_lt),
        .alu_ltu   (alu_ltu),
        .pc_write  (pc_write),
        .ir_write  (ir_write),
        .reg_write (reg_write),
        .mem_write (mem_write),
        .alu_src_a (alu_src_a),
        .alu_src_b (alu_src_b),
        .alu_ctrl  (alu_ctrl),
        .wb_sel    (wb_sel),
        .pc_sel    (pc_sel),
        .state_dbg (state_dbg)
    );

endmodule