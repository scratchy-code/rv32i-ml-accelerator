`timescale 1ns / 1ps

module ml_accel (
    input  wire        clk,
    input  wire        rst,
    input  wire        we,
    input  wire [11:0] addr,       // Offset from 0x8000_0000
    input  wire [31:0] wdata,
    output reg  [31:0] rdata,
    output wire [3:0]  pred_digit_dbg,
    output wire        done_dbg
);

    // 16 words x 4 bytes = 64 pixels (8x8 grid)
    reg [7:0] pixels [0:63];

    // Weight ROM: 10 classes (0..9) x 64 signed INT8 weights = 640 weights
    reg signed [7:0] weights [0:639];

    // Helper task to load an 8-pixel row for a given digit class
    task set_row;
        input [3:0] cls;
        input [2:0] row;
        input signed [7:0] p0, p1, p2, p3, p4, p5, p6, p7;
        integer base;
        begin
            base = cls * 64 + row * 8;
            weights[base + 0] = p0; weights[base + 1] = p1;
            weights[base + 2] = p2; weights[base + 3] = p3;
            weights[base + 4] = p4; weights[base + 5] = p5;
            weights[base + 6] = p6; weights[base + 7] = p7;
        end
    endtask

    integer idx;
    integer r;
    initial begin
        for (idx = 0; idx < 64; idx = idx + 1)
            pixels[idx] = 8'd0;
        for (idx = 0; idx < 640; idx = idx + 1)
            weights[idx] = -8'sd2; // Slight background penalty

        // Digit 0 template
        set_row(0,0, -2, 4, 8, 8, 8, 4,-2,-2);
        set_row(0,1, -2, 8, 4,-4,-4, 8, 4,-2);
        set_row(0,2, -2, 8,-4,-4,-4,-4, 8,-2);
        set_row(0,3, -2, 8,-4,-4,-4,-4, 8,-2);
        set_row(0,4, -2, 8,-4,-4,-4,-4, 8,-2);
        set_row(0,5, -2, 8,-4,-4,-4,-4, 8,-2);
        set_row(0,6, -2, 8, 4,-4,-4, 8, 4,-2);
        set_row(0,7, -2, 4, 8, 8, 8, 4,-2,-2);

        // Digit 1 template
        set_row(1,0, -2,-2, 4, 8, 4,-2,-2,-2);
        set_row(1,1, -2, 4, 8, 8, 4,-2,-2,-2);
        set_row(1,2, -2,-2,-2, 8, 4,-2,-2,-2);
        set_row(1,3, -2,-2,-2, 8, 4,-2,-2,-2);
        set_row(1,4, -2,-2,-2, 8, 4,-2,-2,-2);
        set_row(1,5, -2,-2,-2, 8, 4,-2,-2,-2);
        set_row(1,6, -2,-2,-2, 8, 4,-2,-2,-2);
        set_row(1,7, -2, 4, 8, 8, 8, 4,-2,-2);

        // Digit 2 template
        set_row(2,0, -2, 4, 8, 8, 8, 4,-2,-2);
        set_row(2,1, -2, 8, 2,-4,-4, 8, 4,-2);
        set_row(2,2, -2,-2,-4,-4,-4, 8, 4,-2);
        set_row(2,3, -2,-2,-2, 4, 8, 4,-2,-2);
        set_row(2,4, -2,-2, 4, 8, 2,-2,-2,-2);
        set_row(2,5, -2, 4, 8,-2,-4,-4,-2,-2);
        set_row(2,6, -2, 8, 4,-4,-4,-4,-2,-2);
        set_row(2,7, -2, 8, 8, 8, 8, 8, 4,-2);

        // Digit 3 template
        set_row(3,0, -2, 4, 8, 8, 8, 4,-2,-2);
        set_row(3,1, -2, 8, 2,-4,-4, 8, 4,-2);
        set_row(3,2, -2,-2,-4,-4,-4, 8, 4,-2);
        set_row(3,3, -2,-2, 4, 8, 8, 4,-2,-2);
        set_row(3,4, -2,-2,-4,-4,-4, 8, 4,-2);
        set_row(3,5, -2,-2,-4,-4,-4, 8, 4,-2);
        set_row(3,6, -2, 8, 2,-4,-4, 8, 4,-2);
        set_row(3,7, -2, 4, 8, 8, 8, 4,-2,-2);

        // Digit 4 template
        set_row(4,0, -2,-2,-2, 4, 8, 4,-2,-2);
        set_row(4,1, -2,-2, 4, 8, 8, 4,-2,-2);
        set_row(4,2, -2, 4, 8,-2, 8, 4,-2,-2);
        set_row(4,3, -2, 8, 2,-2, 8, 4,-2,-2);
        set_row(4,4, -2, 8, 8, 8, 8, 8, 4,-2);
        set_row(4,5, -2,-2,-2,-2, 8, 4,-2,-2);
        set_row(4,6, -2,-2,-2,-2, 8, 4,-2,-2);
        set_row(4,7, -2,-2,-2,-2, 8, 4,-2,-2);

        // Digit 5 template
        set_row(5,0, -2, 8, 8, 8, 8, 8, 4,-2);
        set_row(5,1, -2, 8, 2,-4,-4,-4,-2,-2);
        set_row(5,2, -2, 8, 4,-4,-4,-4,-2,-2);
        set_row(5,3, -2, 8, 8, 8, 8, 4,-2,-2);
        set_row(5,4, -2,-2,-4,-4,-4, 8, 4,-2);
        set_row(5,5, -2,-2,-4,-4,-4, 8, 4,-2);
        set_row(5,6, -2, 8, 2,-4,-4, 8, 4,-2);
        set_row(5,7, -2, 4, 8, 8, 8, 4,-2,-2);

        // Digit 6 template
        set_row(6,0, -2, 4, 8, 8, 8, 4,-2,-2);
        set_row(6,1, -2, 8, 2,-4,-4,-4,-2,-2);
        set_row(6,2, -2, 8,-4,-4,-4,-4,-2,-2);
        set_row(6,3, -2, 8, 8, 8, 8, 4,-2,-2);
        set_row(6,4, -2, 8, 2,-4,-4, 8, 4,-2);
        set_row(6,5, -2, 8,-4,-4,-4, 8, 4,-2);
        set_row(6,6, -2, 8, 2,-4,-4, 8, 4,-2);
        set_row(6,7, -2, 4, 8, 8, 8, 4,-2,-2);

        // Digit 7 template
        set_row(7,0, -2, 8, 8, 8, 8, 8, 4,-2);
        set_row(7,1, -2,-2,-4,-4,-4, 8, 4,-2);
        set_row(7,2, -2,-2,-4,-4, 4, 8,-2,-2);
        set_row(7,3, -2,-2,-2, 4, 8, 2,-2,-2);
        set_row(7,4, -2,-2, 4, 8, 2,-2,-2,-2);
        set_row(7,5, -2,-2, 8, 4,-2,-2,-2,-2);
        set_row(7,6, -2,-2, 8, 4,-2,-2,-2,-2);
        set_row(7,7, -2,-2, 8, 4,-2,-2,-2,-2);

        // Digit 8 template
        set_row(8,0, -2, 4, 8, 8, 8, 4,-2,-2);
        set_row(8,1, -2, 8, 2,-4,-4, 8, 4,-2);
        set_row(8,2, -2, 8, 2,-4,-4, 8, 4,-2);
        set_row(8,3, -2, 4, 8, 8, 8, 4,-2,-2);
        set_row(8,4, -2, 8, 2,-4,-4, 8, 4,-2);
        set_row(8,5, -2, 8, 2,-4,-4, 8, 4,-2);
        set_row(8,6, -2, 8, 2,-4,-4, 8, 4,-2);
        set_row(8,7, -2, 4, 8, 8, 8, 4,-2,-2);

        // Digit 9 template
        set_row(9,0, -2, 4, 8, 8, 8, 4,-2,-2);
        set_row(9,1, -2, 8, 2,-4,-4, 8, 4,-2);
        set_row(9,2, -2, 8, 2,-4,-4, 8, 4,-2);
        set_row(9,3, -2, 4, 8, 8, 8, 8, 4,-2);
        set_row(9,4, -2,-2,-4,-4,-4, 8, 4,-2);
        set_row(9,5, -2,-2,-4,-4,-4, 8, 4,-2);
        set_row(9,6, -2, 8, 2,-4,-4, 8, 4,-2);
        set_row(9,7, -2, 4, 8, 8, 8, 4,-2,-2);
    end

    // MAC Inference Engine State Machine
    localparam M_IDLE    = 2'd0;
    localparam M_COMPUTE = 2'd1;
    localparam M_DONE    = 2'd2;

    reg [1:0]         m_state;
    reg               busy;
    reg               done;
    reg [3:0]         cls_cnt;
    reg [5:0]         pix_cnt;
    reg signed [31:0] acc;
    reg signed [31:0] best_score;
    reg [3:0]         best_digit;

    wire [9:0]        w_addr  = cls_cnt * 10'd64 + pix_cnt;
    wire signed [8:0] pix_s   = {1'b0, pixels[pix_cnt]}; // Unsigned pixel -> positive signed
    wire signed [7:0] w_s     = weights[w_addr];
    wire signed [16:0] prod   = pix_s * w_s;
    wire signed [31:0] next_acc = acc + {{15{prod[16]}}, prod};

    wire [3:0] word_idx = addr[5:2];

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            m_state    <= M_IDLE;
            busy       <= 1'b0;
            done       <= 1'b0;
            cls_cnt    <= 4'd0;
            pix_cnt    <= 6'd0;
            acc        <= 32'sd0;
            best_score <= -32'sd2147483647;
            best_digit <= 4'd0;
        end else begin
            // Handle MMIO pixel buffer writes (0x8000_0100 .. 0x8000_013C)
            if (we && (addr[11:8] == 4'h1)) begin
                pixels[{word_idx, 2'b00}] <= wdata[7:0];
                pixels[{word_idx, 2'b01}] <= wdata[15:8];
                pixels[{word_idx, 2'b10}] <= wdata[23:16];
                pixels[{word_idx, 2'b11}] <= wdata[31:24];
            end

            case (m_state)
                M_IDLE: begin
                    if (we && (addr == 12'h000) && wdata[0]) begin
                        $display("--- Received 8x8 Pixel Grid ---");
                        for (r = 0; r < 64; r = r + 8) begin
                            $display("%2d %2d %2d %2d %2d %2d %2d %2d",
                                pixels[r+0], pixels[r+1], pixels[r+2], pixels[r+3],
                                pixels[r+4], pixels[r+5], pixels[r+6], pixels[r+7]);
                        end
                        m_state    <= M_COMPUTE;
                        busy       <= 1'b1;
                        done       <= 1'b0;
                        cls_cnt    <= 4'd0;
                        pix_cnt    <= 6'd0;
                        acc        <= 32'sd0;
                        best_score <= -32'sd2147483647;
                        best_digit <= 4'd0;
                    end
                end

                M_COMPUTE: begin
                    if (pix_cnt == 6'd63) begin
                        $display("Class %0d Score = %0d", cls_cnt, next_acc);
                        if (next_acc > best_score) begin
                            best_score <= next_acc;
                            best_digit <= cls_cnt;
                        end
                        acc     <= 32'sd0;
                        pix_cnt <= 6'd0;

                        if (cls_cnt == 4'd9) begin
                            m_state <= M_DONE;
                            busy    <= 1'b0;
                            done    <= 1'b1;
                        end else begin
                            cls_cnt <= cls_cnt + 4'd1;
                        end
                    end else begin
                        acc     <= next_acc;
                        pix_cnt <= pix_cnt + 6'd1;
                    end
                end

                M_DONE: begin
                    if (we && (addr == 12'h000) && wdata[0]) begin
                        m_state    <= M_COMPUTE;
                        busy       <= 1'b1;
                        done       <= 1'b0;
                        cls_cnt    <= 4'd0;
                        pix_cnt    <= 6'd0;
                        acc        <= 32'sd0;
                        best_score <= -32'sd2147483647;
                        best_digit <= 4'd0;
                    end
                end

                default: m_state <= M_IDLE;
            endcase
        end
    end

    // MMIO Read Mux
    always @(*) begin
        case (addr)
            12'h004: rdata = {30'd0, done, busy};
            12'h008: rdata = {28'd0, best_digit};
            12'h00C: rdata = best_score;
            default: rdata = 32'd0;
        endcase
    end

    assign pred_digit_dbg = best_digit;
    assign done_dbg       = done;

endmodule