`timescale 1ns / 1ps

module imem (
    input  wire [31:0] addr,
    output wire [31:0] rdata
);

    reg [31:0] rom [0:255];
    integer i;

    initial begin
        for (i = 0; i < 256; i = i + 1)
            rom[i] = 32'h00000013; // NOP

        // x1 = 0x8000_0000 (ML Accelerator MMIO Base)
        rom[0]  = 32'h800000b7; // lui  x1, 0x80000

        // Row 0: [0, 15, 15, 15] -> 0x0f0f0f00 | [15, 15, 10, 0] -> 0x000a0f0f
        rom[1]  = 32'h0f0f1137; // lui  x2, 0x0f0f1
        rom[2]  = 32'hf0010113; // addi x2, x2, -256   (0x0f0f0f00)
        rom[3]  = 32'h1020a023; // sw   x2, 0x100(x1)
        rom[4]  = 32'h000a1137; // lui  x2, 0x000a1
        rom[5]  = 32'hf0f10113; // addi x2, x2, -241   (0x000a0f0f)
        rom[6]  = 32'h1020a223; // sw   x2, 0x104(x1)

        // Row 1: [0, 0, 0, 0] | [0, 15, 10, 0] -> 0x000a0f00
        rom[7]  = 32'h1000a423; // sw   x0, 0x108(x1)
        rom[8]  = 32'h000a1137; // lui  x2, 0x000a1
        rom[9]  = 32'hf0010113; // addi x2, x2, -256   (0x000a0f00)
        rom[10] = 32'h1020a623; // sw   x2, 0x10C(x1)

        // Row 2: [0, 0, 0, 0] | [10, 15, 0, 0] -> 0x00000f0a
        rom[11] = 32'h1000a823; // sw   x0, 0x110(x1)
        rom[12] = 32'h00001137; // lui  x2, 0x00001
        rom[13] = 32'hf0a10113; // addi x2, x2, -246   (0x00000f0a)
        rom[14] = 32'h1020aa23; // sw   x2, 0x114(x1)

        // Row 3: [0, 0, 0, 10] -> 0x0a000000 | [15, 0, 0, 0] -> 0x0000000f
        rom[15] = 32'h0a000137; // lui  x2, 0x0a000
        rom[16] = 32'h1020ac23; // sw   x2, 0x118(x1)
        rom[17] = 32'h00f00113; // addi x2, x0, 15     (0x0000000f)
        rom[18] = 32'h1020ae23; // sw   x2, 0x11C(x1)
        rom[19] = 32'h00000013; // nop

        // Row 4: [0, 0, 10, 15] -> 0x0f0a0000 | [0, 0, 0, 0]
        rom[20] = 32'h0f0a0137; // lui  x2, 0x0f0a0
        rom[21] = 32'h1220a023; // sw   x2, 0x120(x1)
        rom[22] = 32'h1200a223; // sw   x0, 0x124(x1)
        rom[23] = 32'h00000013; // nop

        // Row 5: [0, 0, 15, 10] -> 0x0a0f0000 | [0, 0, 0, 0]
        rom[24] = 32'h0a0f0137; // lui  x2, 0x0a0f0
        rom[25] = 32'h1220a423; // sw   x2, 0x128(x1)
        rom[26] = 32'h1200a623; // sw   x0, 0x12C(x1)

        // Row 6: [0, 0, 15, 10] -> 0x0a0f0000 | [0, 0, 0, 0]
        rom[27] = 32'h0a0f0137; // lui  x2, 0x0a0f0
        rom[28] = 32'h1220a823; // sw   x2, 0x130(x1)
        rom[29] = 32'h1200aa23; // sw   x0, 0x134(x1)

        // Row 7: [0, 0, 15, 10] -> 0x0a0f0000 | [0, 0, 0, 0]
        rom[30] = 32'h0a0f0137; // lui  x2, 0x0a0f0
        rom[31] = 32'h1220ac23; // sw   x2, 0x138(x1)
        rom[32] = 32'h1200ae23; // sw   x0, 0x13C(x1)

        // Trigger Accelerator: CTRL (0x8000_0000) = 1
        rom[33] = 32'h00100113; // addi x2, x0, 1
        rom[34] = 32'h0020a023; // sw   x2, 0x000(x1)

        // Poll STATUS (0x8000_0004) until bit 1 (DONE) is set
        rom[35] = 32'h0040a183; // lw   x3, 0x004(x1)
        rom[36] = 32'h0021f193; // andi x3, x3, 2
        rom[37] = 32'hfe018ce3; // beq  x3, x0, -8

        // Read predicted digit from RESULT (0x8000_0008) into x4 and score into x5
        rom[38] = 32'h0080a203; // lw   x4, 0x008(x1)
        rom[39] = 32'h00c0a283; // lw   x5, 0x00C(x1)
        rom[40] = 32'h00000063; // beq  x0, x0, 0   (halt)
    end

    assign rdata = rom[addr[9:2]];

endmodule