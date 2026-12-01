`timescale 1ns / 1ps

module dmem (
    input  wire        clk,
    input  wire        we,
    input  wire [2:0]  funct3,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    output reg  [31:0] rdata
);

    reg [31:0] ram [0:255];
    integer i;

    initial begin
        for (i = 0; i < 256; i = i + 1)
            ram[i] = 32'd0;
    end

    wire [7:0]  word_addr = addr[9:2];
    wire [1:0]  byte_off  = addr[1:0];
    wire [31:0] raw_word  = ram[word_addr];

    always @(posedge clk) begin
        if (we) begin
            case (funct3)
                3'b000: begin // SB
                    case (byte_off)
                        2'b00: ram[word_addr][7:0]   <= wdata[7:0];
                        2'b01: ram[word_addr][15:8]  <= wdata[7:0];
                        2'b10: ram[word_addr][23:16] <= wdata[7:0];
                        2'b11: ram[word_addr][31:24] <= wdata[7:0];
                    endcase
                end
                3'b001: begin // SH
                    if (byte_off[1] == 1'b0)
                        ram[word_addr][15:0]  <= wdata[15:0];
                    else
                        ram[word_addr][31:16] <= wdata[15:0];
                end
                default: ram[word_addr] <= wdata; // SW
            endcase
        end
    end

    reg [7:0]  sel_byte;
    reg [15:0] sel_half;

    always @(*) begin
        case (byte_off)
            2'b00: sel_byte = raw_word[7:0];
            2'b01: sel_byte = raw_word[15:8];
            2'b10: sel_byte = raw_word[23:16];
            2'b11: sel_byte = raw_word[31:24];
        endcase
        sel_half = byte_off[1] ? raw_word[31:16] : raw_word[15:0];

        case (funct3)
            3'b000:  rdata = {{24{sel_byte[7]}}, sel_byte};   // LB
            3'b001:  rdata = {{16{sel_half[15]}}, sel_half};  // LH
            3'b100:  rdata = {24'd0, sel_byte};               // LBU
            3'b101:  rdata = {16'd0, sel_half};               // LHU
            default: rdata = raw_word;                        // LW
        endcase
    end

endmodule