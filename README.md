# rv32i-ml-accelerator

# RV32I SoC with Memory-Mapped 8×8 ML Digit Classifier

A 32-bit multi-cycle RISC-V (`RV32I`) processor written in Verilog, integrated with a custom memory-mapped `INT8` Multiply-Accumulate (MAC) hardware accelerator for classifying handwritten digits (`0–9`) on an $8 \times 8$ pixel grid.

Designed with a Harvard memory interface and cleanly partitioned stage boundaries (`IF`, `ID`, `EX`, `MEM`, `WB`) to support a direct upgrade to a 5-stage pipelined microarchitecture.

---

## System Architecture

```text
                  +---------------------------------------+
                  |            soc_top.v                  |
                  |                                       |
   +----------+   |   +-------------+     +-----------+   |
   |  imem.v  |<--+-->|             |     |  dmem.v   |   |
   | (Instr   |   |   | rv32i_core  |<--->| (Data RAM |   |
   |   ROM)   |   |   | (Multi-Cycle|  |  |  0x0000+) |   |
   +----------+   |   |   RV32I)    |  |  +-----------+   |
                  |   +-------------+  |                  |
                  |                    |  +-----------+   |
                  |   Address Decoder  +->| ml_accel  |   |
                  |   (0x8000_0000+)      | (8x8 INT8 |   |
                  |                       |  MAC +    |   |
                  |                       |  Argmax)  |   |
                  |                       +-----------+   |
                  +---------------------------------------+
```

### Key Features
* **Full Unprivileged RV32I Base ISA:** Supports all R-type, I-type, S-type, B-type, U-type, and J-type instructions, including sub-word loads/stores (`LB`/`LBU`/`LH`/`LHU`/`SB`/`SH`) with sign-extension.
* **Pipeline-Ready Harvard Design:** Separate instruction (`imem`) and data (`dmem`) buses eliminate structural hazards for future pipelining.
* **Memory-Mapped ML Accelerator (`ml_accel.v`):**
  * 64-pixel ($8 \times 8$) input buffer packed into 16 32-bit words (4 `UINT8` pixels per word).
  * 10-class $\times$ 64-weight signed `INT8` weight ROM (640 weights).
  * Sequential signed MAC inference FSM (`640` MAC cycles) with on-chip `argmax` classification (`0–9`).

---

## MMIO Register Map (`0x8000_0000` Base)

| Address | Register | Access | Description |
| :--- | :--- | :--- | :--- |
| `0x8000_0000` | `CTRL` | W | Bit `0`: Write `1` to start inference |
| `0x8000_0004` | `STATUS` | R | Bit `0`: `BUSY`, Bit `1`: `DONE` |
| `0x8000_0008` | `RESULT` | R | Bits `[3:0]`: Predicted digit (`0–9`) |
| `0x8000_000C` | `SCORE` | R | Signed 32-bit winning dot-product score |
| `0x8000_0100` – `0x8000_013C` | `PIXEL_BUF[0..15]` | W | 16 words packing 64 `UINT8` pixels (row-major) |

---

## Module Hierarchy

```text
├── rtl/
│   ├── soc_top.v       # Top-level SoC & MMIO address decoder (0x8000_0000+)
│   ├── rv32i_core.v    # Multi-cycle RV32I datapath & inter-stage registers
│   ├── control_fsm.v   # 5-state control FSM (FETCH, DECODE, EXEC, MEM, WB)
│   ├── alu.v           # 32-bit RV32I ALU + branch comparison flags
│   ├── regfile.v       # 32x32-bit register file (x0 hardwired to 0)
│   ├── imm_gen.v       # I, S, B, U, J immediate sign-extender
│   ├── imem.v          # Word-aligned instruction ROM
│   ├── dmem.v          # Byte/halfword/word addressable data RAM
│   └── ml_accel.v      # 8x8 INT8 MAC & argmax digit classifier
└── tb/
    └── rv32i_tb.v      # Self-checking simulation testbench
```

---

## Verification & Simulation Results

Simulated in **AMD Vivado 2025.2 (XSim)** at 100 MHz (`10 ns` clock period), targeting Artix-7 (`xc7a100tcsg324-1`).

| Testbench Milestone | Description | Verified Result | Cycle Count |
| :--- | :--- | :--- | :--- |
| **1. RV32I Core Bring-Up** | Loop sum ($1 + 2 + 3 + 4 + 5$), `SW`/`LW` round-trip, `LUI` + MMIO write | `mmio_result_out = 15` | **84 cycles** |
| **2. End-to-End ML Inference** | CPU loads 64-pixel digit `'7'` to `PIXEL_BUF`, triggers `CTRL`, polls `STATUS`, reads `RESULT` | `Predicted Digit (x4) = 7` | **811 cycles** (~8.1 µs @ 100 MHz) |

<!-- Add your Vivado waveform screenshots to a docs/ folder and uncomment:
![RV32I Core Waveform](docs/rv32i_core_wave.png)
![ML Inference Waveform](docs/ml_inference_wave.png)
-->

---

## How to Run in Vivado
1. Create an RTL project in Vivado (`xc7a100tcsg324-1` or equivalent).
2. Add all `.v` files under `rtl/` as **Design Sources** (`soc_top` as top module) and `tb/rv32i_tb.v` as **Simulation Sources**.
3. Under **Simulation Settings**, set `xsim.simulate.runtime` to `all`.
4. Run **Behavioral Simulation** and inspect the Tcl Console for the `STATUS: PASS` report and waveform traces.

---

## Roadmap
- [x] Multi-cycle RV32I core with Harvard memory interface
- [x] Memory-mapped $8 \times 8$ INT8 MAC & `argmax` accelerator (`ml_accel.v`)
- [x] End-to-end bare-metal firmware verification in Vivado XSim
- [ ] Upgrade `rv32i_core.v` to a 5-stage pipeline (`IF/ID`, `ID/EX`, `EX/MEM`, `MEM/WB`) with data forwarding and load-use hazard detection
- [ ] Load offline-trained quantized `INT8` weights (`weights.mem`) from the UCI $8 \times 8$ handwritten digits dataset
