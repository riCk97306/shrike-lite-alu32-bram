# Architectural Evolution & Area–Latency Trade-Off Analysis of a 32-Bit ALU on Resource-Constrained Renesas ForgeFPGA (Vicharak Shrike Lite)

**Author:** Rick Ghosh  
**Platform:** Vicharak Shrike Lite (Raspberry Pi RP2040 + Renesas ForgeFPGA SLG47910V)  
**Toolchain:** Renesas Go Configure Software Hub (ForgeFPGA Workshop) · Icarus Verilog 12.0  
**Repository:** [https://github.com/riCk97306/fpga-verilog](https://github.com/riCk97306/fpga-verilog) · **Live Workbench:** [https://rick97306.github.io/fpga-verilog/](https://rick97306.github.io/fpga-verilog/)

---

## Abstract

Implementing a full 32-bit Arithmetic Logic Unit (ALU) with hardware multiplication and division on a small-footprint FPGA—the **Renesas ForgeFPGA SLG47910V** (1,120 CLB LUT5s, 140 Logic CLBs, 1,120 CLB Flip-Flops, 8× 4k BRAMs, 19 GPIOs)—presents a severe silicon-area challenge. A conventional 32-bit parallel combinational ALU paired with an SPI slave interface (**V2**) consumes **130 of 140 CLBs (92.86%)** and **689 LUT5s (61.52%)**, leaving almost zero headroom for routing or peripheral expansion.

This paper presents a systematic five-generation architectural optimization (**V1 → V5**) verified through both **post-route Place-and-Route (PNR) timing/resource reports** and **Icarus Verilog RTL simulation**. By progressing from a 32-bit parallel datapath (**V2**) to an 8-bit byte-serial rotating datapath (**V3**), a 1-bit bit-serial shared datapath (**V4**), and finally a **4k BRAM bit-slice architecture with a merged SPI–ALU state machine (V5)**, fabric utilization is reduced from **130 CLBs → 41 CLBs (−68.5%)**, LUT5s drop from **689 → 229 (−66.8%)**, and Flip-Flops plummet from **201 → 51 (−74.6%)**, while post-route $F_{\max}$ improves from **28.774 MHz → 32.484 MHz (+12.9%)**.

---

## 1. Target Hardware & System Architecture

The **Vicharak Shrike Lite** pairs an **RP2040 microcontroller** (acting as SPI host, bitstream loader, and USB-serial bridge) with a **Renesas ForgeFPGA SLG47910V** fabric:

| Resource | Available Capacity | Role in Design |
| :--- | :---: | :--- |
| **CLB LUT5s** | 1,120 | Combinational logic, muxes, carry chains, FSM decode |
| **CLB Flip-Flops** | 1,120 | State registers, pipeline latches, operand/result storage (V1–V4) |
| **IOB Flip-Flops** | 736 | I/O pad synchronization |
| **Logic CLBs** | 140 (40 support RAM/SR) | Configurable Logic Blocks (each houses multiple LUTs/FFs) |
| **4k BRAMs** | 8 | 512×8 dual-port block RAM (utilized in **V5** as `BRAM0`) |
| **On-Chip PLL** | 1 | Generates 25.000 MHz system clock (`refdiv=1, fbdiv=21, postdiv1=7, postdiv2=6`) |
| **GPIOs** | 19 | `CLK`, `RESET`, `SPI_SCLK`, `SPI_CS_N`, `SPI_MOSI`, `SPI_MISO` |

### 1.1 Supported 32-Bit Instruction Set & Status Flags

All SPI-enabled revisions (**V2–V5**) support an 11-operation 32-bit instruction set over a **72-bit SPI transaction** (`8-bit CMD + 32-bit A + 32-bit B` in; `8-bit STATUS + 32-bit Result/LO + 32-bit Aux/HI` out):

| `CMD` (Hex) | Mnemonic | Operation | Aux Output (`HI`) | Flags Updated |
| :---: | :---: | :--- | :---: | :--- |
| `0x00` | `ADD` | `A + B` | `0` | `C, Z, N, V` |
| `0x01` | `SUB` | `A - B` | `0` | `C (not borrow), Z, N, V` |
| `0x02` | `AND` | `A & B` | `0` | `Z, N` |
| `0x03` | `OR` | `A \| B` | `0` | `Z, N` |
| `0x04` | `XOR` | `A ^ B` | `0` | `Z, N` |
| `0x05` | `NOT` | `~A` | `0` | `Z, N` |
| `0x06` | `SHL` | `A << 1` | `0` | `C (A[31]), Z, N` |
| `0x07` | `SHR` | `A >> 1` | `0` | `C (A[0]), Z, N` |
| `0x08` | `ADC` | `A + B + Cin` | `0` | `C, Z, N, V` |
| `0x09` | `DIV` | Unsigned `A / B` | Remainder (`A % B`) | `Z, N, D (DivZero)` |
| `0x0A` | `MUL` | Unsigned `A × B` | Upper 32 bits (`[63:32]`) | `C (HI != 0), Z, N` |

**Status Byte (`STATUS[4:0]`):** `{3'b000, Carry, Zero, Negative, Overflow, DivZero}`.

---

## 2. Master Benchmark Comparison (Post-Route PNR & Simulation)

### 2.1 ForgeFPGA Post-Route Resource & Timing Metrics

| Metric | Project 1: Full Adder | ALU V1 (GPIO) | ALU V2 (Parallel+SPI) | ALU V3 (8-Bit Serial) | ALU V4 (1-Bit Serial) | ALU V5 (BRAM Slice) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Architecture** | 1-bit Comb. | 32b Parallel + GPIO | 32b Parallel + SPI | 8b Rotating Datapath | 1b Shared Datapath | 1b + 4k BRAM + Merged FSM |
| **CLB LUT5s** | 2 (0.18%) | *Unrouted baseline* | 689 (61.52%) | 565 (50.45%) | 509 (45.45%) | **229 (20.45%)** |
| **Floorplan LUT Usage** | 0.2% | — | 85.9% | 66.8% | 61.1% | **27.5%** |
| **CLB FFs** | 0 | — | 197 (17.59%) | 209 (18.66%) | 213 (19.02%) | **44 (3.93%)** |
| **IOB FFs** | 0 | — | 4 (0.54%) | 4 (0.54%) | 4 (0.54%) | **7 (0.95%)** |
| **Total FFs** | 0 | — | 201 | 213 | 217 | **51** |
| **Logic CLBs (of 140)** | 1 (0.71%) | — | 130 (92.86%) | 94 (67.14%) | 86 (61.43%) | **41 (29.29%)** |
| **4k BRAMs (of 8)** | 0 | 0 | 0 | 0 | 0 | **1 (12.50%)** |
| **PLLs / OSCs** | 0 / 0 | 0 / 0 | 1 / 1 | 1 / 1 | 1 / 1 | 1 / 1 |
| **Target Clock** | Virtual | Unconstrained | 25.000 MHz | 25.000 MHz | 25.000 MHz | 25.000 MHz |
| **Achievable Period** | — | — | 34,754 ps | 30,986 ps | 32,273 ps | **30,784 ps** |
| **Post-Route $F_{\max}$** | — | — | 28.774 MHz | 32.273 MHz | 30.986 MHz | **32.484 MHz** |
| **Worst Negative Slack** | — | — | +5,245 ps | +9,013 ps | +7,726 ps | **+9,215 ps** |

![FPGA Resource Utilization Chart](./docs/charts/clb_lut_comparison.svg)

![Post-Route Timing and Fmax Chart](./docs/charts/timing_fmax_comparison.svg)

### 2.2 Icarus Verilog Simulation Latency & Verification

Measured with `iverilog 12.0` + `vvp` at 25 MHz (`40 ns` clock period) for `A=100, B=25` (`ADD`, `MUL`) and `A=100, B=3` (`DIV`):

| Operation | ALU V2 (Parallel) | ALU V3 (8-Bit Serial) | ALU V4 (1-Bit Serial) | ALU V5 (1-Bit + BRAM) |
| :--- | :---: | :---: | :---: | :---: |
| **`ADD` / `SUB`** | 1 cycle (40 ns) | 5 cycles (200 ns) | 33 cycles (1.32 µs) | 260 cycles (10.40 µs) |
| **`MUL` (100 × 25)** | 33 cycles (1.32 µs) | 78 cycles (3.12 µs) | 162 cycles (6.48 µs) | 4,868 cycles (194.72 µs) |
| **`DIV` (100 ÷ 3)** | 33 cycles (1.32 µs) | 282 cycles (11.28 µs) | 2,018 cycles (80.72 µs) | 8,324 cycles (332.96 µs) |
| **Testbench Suite** | 13 / 13 SPI PASS | 1,192 / 1,192 PASS | 1,200 / 1,200 PASS | 5 / 5 BRAM-SPI PASS |

![Cycle Latency Comparison Chart](./docs/charts/cycle_latency_comparison.svg)

---

## 3. Version-by-Version Architectural Evolution

### 3.1 V1 → V2: Replacing Bit-Banged GPIO with SPI Slave + 25 MHz PLL
- **V1 Bottleneck:** `main.v` used a 64-bit `InputRegister` and 101-bit `OutputRegister` shifted manually via GPIO pins (`LOAD`, `DATA_IN`, `SHIFT_OUT`, `DATA_OUT`), with no on-chip PLL constraint.
- **V2 Improvement:** Introduced `spi_slave.v` (clock-domain-synchronized `SPI_SCLK`, `SPI_CS_N`, `SPI_MOSI`, `SPI_MISO`) and configured the ForgeFPGA on-chip PLL for **25.000 MHz**.
- **Remaining Problem:** `alu32_top.v` instantiated a full 32-bit combinational ALU alongside 32-bit shift/add registers. Post-route utilization hit **130 / 140 CLBs (92.86%)** and **85.9% LUT floorplan density**, causing severe routing congestion and limiting $F_{\max}$ to **28.774 MHz**.

### 3.2 V2 → V3: 8-Bit Byte-Serial Rotating Datapath
- **V3 Innovation:** Instead of a 32-bit-wide carry chain and wide output multiplexers, V3 processes **8 bits per clock cycle** using a single 8-bit carry chain (`Extended = {1'b0, X, 1'b1} + {1'b0, Ymod, CarryByte}`). The 32-bit `HI`, `LO`, and `Operand` registers rotate by 8 bits each cycle, returning to their aligned order after 4 cycles—eliminating variable-width bit-select muxes.
- **Measured Gain:** LUT5s dropped **689 → 565 (−18.0%)**, CLBs dropped **130 → 94 (−27.7%)**, and $F_{\max}$ jumped **28.774 → 32.273 MHz (+12.2%)**.

### 3.3 V3 → V4: 1-Bit Bit-Serial Shared Datapath
- **V4 Innovation:** Shrunk the 8-bit arithmetic/logic unit down to a **single 1-bit shared datapath** (`alu32_top.v`), reducing combinational LUTs by another **56 LUT5s (565 → 509)** and CLBs **94 → 86 (61.43%)**.
- **Why FFs Increased Slightly (213 → 217):** While combinational logic shrank, all 32-bit operands (`A`, `B`, `HI`, `LO`) and the `spi_slave` buffers still lived in CLB Flip-Flops. To break the ~200-FF floor, storage itself had to leave the CLB fabric.

### 3.4 V4 → V5: 4k BRAM Bit-Slice Architecture + Merged SPI–ALU FSM
- **V5 Breakthrough:** `main.v` eliminates `spi_slave.v` and all 32-bit/64-bit fabric registers entirely. Instead, it maps **1 × 4k BRAM (`BRAM0` in 512×8 mode)** so that each address `0..31` stores bit `i` of `{HI[i], LO[i], B[i], A[i]}` in `BRAM0_DATA[3:0]`.
- **Single 1-Bit Full Adder:** One combinational full adder (`sum = x ^ ym ^ carry; co = ...`) executes `ADD`, `SUB`, `ADC`, `MUL`, and restoring `DIV` by streaming bit slices through `BRAM0` (3 read clocks + 1 execute/writeback cycle per bit).
- **Measured Gain:**
  - **LUT5s:** `509 → 229` (**−55.0% vs V4**, **−66.8% vs V2**)
  - **Flip-Flops:** `217 → 51` (**−76.5% vs V4**, **−74.6% vs V2**)
  - **Logic CLBs:** `86 → 41` (**29.29%** of chip — **70.7% of the FPGA is now free!**)
  - **$F_{\max}$:** **32.484 MHz** (+9,215 ps setup slack)

---

## 4. Real VCD Digital Timing Waveforms (V1 → V5)

The figure below renders actual signal transitions extracted directly from our Icarus Verilog VCD dumps (`v1_wave.vcd` through `v5_wave.vcd`):

![Real VCD Waveforms for V1 through V5](./docs/charts/waveforms_v1_v5.svg)

---

## 5. Conclusion

Across five hardware iterations on the Renesas ForgeFPGA SLG47910V, **V5** proves that **bit-serial BRAM slicing** is an extraordinarily effective technique for ultra-compact FPGAs: it trades deterministic microsecond-scale latency (`10.4 µs` ADD, `194.7 µs` MUL, `333.0 µs` DIV—still faster than a 100 kHz SPI bus!) for a **68.5% reduction in CLB usage** and **74.6% reduction in Flip-Flops**, freeing over **70% of the FPGA fabric** for additional peripherals.
