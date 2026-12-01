`timescale 1ns / 1ps

module rv32i_tb;

    reg         clk;
    reg         rst;
    wire [31:0] mmio_result_out;
    wire        mmio_write_strobe;
    wire [2:0]  cpu_state_dbg;

    soc_top dut (
        .clk               (clk),
        .rst               (rst),
        .mmio_result_out   (mmio_result_out),
        .mmio_write_strobe (mmio_write_strobe),
        .cpu_state_dbg     (cpu_state_dbg)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    integer cycle_count = 0;

    always @(posedge clk) begin
        if (!rst) begin
            cycle_count <= cycle_count + 1;

            // Detect when CPU reads the final score into x5 (PC == 0xA0)
            if (dut.u_core.pc == 32'h000000A0 && cpu_state_dbg == 3'd0) begin
                $display("==================================================");
                $display("[Cycle %0d] ML INFERENCE COMPLETE!", cycle_count);
                $display("  Predicted Digit (x4) : %0d", dut.u_core.u_regfile.regs[4]);
                $display("  Confidence Score (x5): %0d", $signed(dut.u_core.u_regfile.regs[5]));
                if (dut.u_core.u_regfile.regs[4] == 32'd7)
                    $display("  STATUS: PASS (Correctly classified 8x8 digit '7')");
                else
                    $display("  STATUS: FAIL (Expected 7, got %0d)", dut.u_core.u_regfile.regs[4]);
                $display("==================================================");
                #30;
                $finish;
            end
        end
    end

    initial begin
        rst = 1;
        #25;
        rst = 0;
        #20000;
        $display("TIMEOUT: Inference did not complete in 2000 cycles.");
        $finish;
    end

endmodule