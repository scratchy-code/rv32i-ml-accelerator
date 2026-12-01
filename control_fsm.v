`timescale 1ns / 1ps

module control_fsm (
    input  wire       clk,
    input  wire       rst,
    input  wire [6:0] opcode,
    input  wire [2:0] funct3,
    input  wire [6:0] funct7,
    input  wire       alu_zero,
    input  wire       alu_lt,
    input  wire       alu_ltu,

    output reg        pc_write,
    output reg        ir_write,
    output reg        reg_write,
    output reg        mem_write,
    output reg  [1:0] alu_src_a,   // 00: rs1_reg, 01: pc_reg, 10: 32'd0
    output reg        alu_src_b,   // 0: rs2_reg, 1: imm
    output reg  [3:0] alu_ctrl,
    output reg  [1:0] wb_sel,      // 00: alu_out, 01: mdr, 10: pc_plus4
    output reg  [1:0] pc_sel,      // 00: pc+4, 01: branch/jal target, 10: jalr target
    output reg  [2:0] state_dbg
);

    localparam S_FETCH   = 3'd0;
    localparam S_DECODE  = 3'd1;
    localparam S_EXECUTE = 3'd2;
    localparam S_MEM     = 3'd3;
    localparam S_WB      = 3'd4;

    localparam OP_RTYPE  = 7'b0110011;
    localparam OP_IMM    = 7'b0010011;
    localparam OP_LOAD   = 7'b0000011;
    localparam OP_STORE  = 7'b0100011;
    localparam OP_BRANCH = 7'b1100011;
    localparam OP_JAL    = 7'b1101111;
    localparam OP_JALR   = 7'b1100111;
    localparam OP_LUI    = 7'b0110111;
    localparam OP_AUIPC  = 7'b0010111;

    reg [2:0] state, next_state;

    always @(posedge clk or posedge rst) begin
        if (rst)
            state <= S_FETCH;
        else
            state <= next_state;
    end

    always @(*) begin
        state_dbg = state;
        case (state)
            S_FETCH:  next_state = S_DECODE;
            S_DECODE: next_state = S_EXECUTE;
            S_EXECUTE: begin
                case (opcode)
                    OP_LOAD, OP_STORE: next_state = S_MEM;
                    OP_BRANCH:         next_state = S_FETCH;
                    default:           next_state = S_WB;
                endcase
            end
            S_MEM: begin
                if (opcode == OP_LOAD)
                    next_state = S_WB;
                else
                    next_state = S_FETCH;
            end
            S_WB:     next_state = S_FETCH;
            default:  next_state = S_FETCH;
        endcase
    end

    reg branch_taken;
    always @(*) begin
        case (funct3)
            3'b000: branch_taken = alu_zero;        // BEQ
            3'b001: branch_taken = !alu_zero;       // BNE
            3'b100: branch_taken = alu_lt;          // BLT
            3'b101: branch_taken = !alu_lt;         // BGE
            3'b110: branch_taken = alu_ltu;         // BLTU
            3'b111: branch_taken = !alu_ltu;        // BGEU
            default: branch_taken = 1'b0;
        endcase
    end

    always @(*) begin
        pc_write  = 1'b0;
        ir_write  = 1'b0;
        reg_write = 1'b0;
        mem_write = 1'b0;
        alu_src_a = 2'b00;
        alu_src_b = 1'b0;
        alu_ctrl  = 4'b0000;
        wb_sel    = 2'b00;
        pc_sel    = 2'b00;

        case (opcode)
            OP_RTYPE: begin
                alu_src_a = 2'b00;
                alu_src_b = 1'b0;
                alu_ctrl  = {funct7[5], funct3};
            end
            OP_IMM: begin
                alu_src_a = 2'b00;
                alu_src_b = 1'b1;
                if (funct3 == 3'b101)
                    alu_ctrl = {funct7[5], funct3}; // SRLI / SRAI
                else
                    alu_ctrl = {1'b0, funct3};
            end
            OP_LOAD, OP_STORE, OP_JALR: begin
                alu_src_a = 2'b00;
                alu_src_b = 1'b1;
                alu_ctrl  = 4'b0000;
            end
            OP_BRANCH: begin
                alu_src_a = 2'b00;
                alu_src_b = 1'b0;
                alu_ctrl  = 4'b1000;
            end
            OP_LUI: begin
                alu_src_a = 2'b10; // 0 + imm
                alu_src_b = 1'b1;
                alu_ctrl  = 4'b0000;
            end
            OP_AUIPC, OP_JAL: begin
                alu_src_a = 2'b01; // PC + imm
                alu_src_b = 1'b1;
                alu_ctrl  = 4'b0000;
            end
            default: ;
        endcase

        case (state)
            S_FETCH: begin
                ir_write = 1'b1;
                pc_write = 1'b1;
                pc_sel   = 2'b00;
            end
            S_EXECUTE: begin
                if (opcode == OP_BRANCH && branch_taken) begin
                    pc_write = 1'b1;
                    pc_sel   = 2'b01;
                end else if (opcode == OP_JAL) begin
                    pc_write = 1'b1;
                    pc_sel   = 2'b01;
                end else if (opcode == OP_JALR) begin
                    pc_write = 1'b1;
                    pc_sel   = 2'b10;
                end
            end
            S_MEM: begin
                if (opcode == OP_STORE)
                    mem_write = 1'b1;
            end
            S_WB: begin
                reg_write = 1'b1;
                if (opcode == OP_LOAD)
                    wb_sel = 2'b01;
                else if (opcode == OP_JAL || opcode == OP_JALR)
                    wb_sel = 2'b10;
                else
                    wb_sel = 2'b00;
            end
            default: ;
        endcase
    end

endmodule