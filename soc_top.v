`timescale 1ns / 1ps

module soc_top (
    input  wire        clk,
    input  wire        rst,
    output wire [31:0] mmio_result_out,
    output wire        mmio_write_strobe,
    output wire [2:0]  cpu_state_dbg
);

    wire [31:0] imem_addr, imem_rdata;
    wire [31:0] dmem_addr, dmem_wdata, dmem_rdata;
    wire        dmem_we;
    wire [2:0]  dmem_funct3;

    // Address decoding: 0x8000_0000+ routes to ML Accelerator MMIO space
    wire is_mmio  = (dmem_addr[31:28] == 4'h8);
    wire ram_we   = dmem_we & ~is_mmio;
    wire accel_we = dmem_we &  is_mmio;

    wire [31:0] ram_rdata;
    wire [31:0] accel_rdata;
    wire [3:0]  pred_digit_dbg;
    wire        accel_done_dbg;

    ml_accel u_ml_accel (
        .clk            (clk),
        .rst            (rst),
        .we             (accel_we),
        .addr           (dmem_addr[11:0]),
        .wdata          (dmem_wdata),
        .rdata          (accel_rdata),
        .pred_digit_dbg (pred_digit_dbg),
        .done_dbg       (accel_done_dbg)
    );

    assign dmem_rdata        = is_mmio ? accel_rdata : ram_rdata;
    assign mmio_result_out   = {28'd0, pred_digit_dbg};
    assign mmio_write_strobe = accel_done_dbg;

    rv32i_core u_core (
        .clk         (clk),
        .rst         (rst),
        .imem_addr   (imem_addr),
        .imem_rdata  (imem_rdata),
        .dmem_addr   (dmem_addr),
        .dmem_wdata  (dmem_wdata),
        .dmem_we     (dmem_we),
        .dmem_funct3 (dmem_funct3),
        .dmem_rdata  (dmem_rdata),
        .state_dbg   (cpu_state_dbg)
    );

    imem u_imem (
        .addr  (imem_addr),
        .rdata (imem_rdata)
    );

    dmem u_dmem (
        .clk    (clk),
        .we     (ram_we),
        .funct3 (dmem_funct3),
        .addr   (dmem_addr),
        .wdata  (dmem_wdata),
        .rdata  (ram_rdata)
    );

endmodule