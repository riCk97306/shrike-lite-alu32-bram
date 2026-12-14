# Shrike Lite 32-Bit BRAM-Sliced FPGA ALU (V1 → V5)

An original, hardware-verified **32-Bit Arithmetic Logic Unit (ALU)** with hardware $\color{#e11d48}{\textbf{32×32→64-bit Multiplication, 32÷32-bit Restoring Division}}$, full status flags (`C, Z, N, V, D`), and an **RP2040 72-bit SPI Slave** interface—iteratively optimized across **five architectural revisions (V1–V5)** on the **Vicharak Shrike Lite** (RP2040 + Renesas ForgeFPGA `SLG47910V`).

> **Repository:** [`riCk97306/shrike-lite-alu32-bram`](https://github.com/riCk97306/shrike-lite-alu32-bram) · **Interactive 3D Workbench:** [`riCk97306.github.io/fpga-verilog`](https://rick97306.github.io/fpga-verilog/)

[![Technical Paper PDF](https://img.shields.io/badge/Technical%20Paper-PAPER.pdf-b45309?style=for-the-badge)](./PAPER.pdf)
[![Benchmark Study](https://img.shields.io/badge/Markdown-PAPER.md-222222?style=for-the-badge)](./PAPER.md)
[![License: MIT Attribution](https://img.shields.io/badge/License-MIT%20(Original%20Hardware)-blue.svg?style=for-the-badge)](./LICENSE)

![Vicharak Shrike Lite FPGA Board 3D Render](./shrike-lite-3d.png)

---

## Originality vs. Vicharak Official Examples

Checked against Vicharak's official `shrike-main/examples/` repository (32 official examples, including `shrike_serv`, `shrike_picorv32`, `vector4_cpu`, `vector8_cpu`, `cordic`, and `spi_loopback_led`):
- **None** of the official Vicharak examples implements a **standalone 32-bit SPI-attached 11-operation ALU** with hardware **32×32→64-bit MUL** and **32÷32-bit restoring DIV**.
- **None** uses this **V5 4k-BRAM bit-slice architecture** (`{HI[i], LO[i], B[i], A[i]}` in `BRAM0` 512×8) with a **merged SPI–ALU FSM**, which cuts ForgeFPGA fabric usage to **41 / 140 CLBs (29.29%)**, **229 / 1,120 LUT5s (20.45%)**, and **51 Flip-Flops**.

---

## Post-Route ForgeFPGA & Simulation Benchmarks (V1 → V5)

| Revision | Architecture | CLB LUT5s (1,120) | Total FFs | Logic CLBs (140) | 4k BRAM (8) | Post-Route $F_{\max}$ | Setup Slack (WNS) | ADD / MUL / DIV Cycles |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **V1** ([`v1/`](./v1/src/)) | 32b Parallel + GPIO Shift I/O | Baseline | — | — | 0 | Unconstrained | — | 1 / 33 / 33 |
| **V2** ([`v2/`](./v2/src/)) | 32b Parallel + SPI + 25 MHz PLL | 689 (61.52%) | 201 | 130 (92.86%) | 0 | 28.774 MHz | +5,245 ps | 1 / 33 / 33 |
| **V3** ([`v3/`](./v3/src/)) | 8-Bit Rotating Byte-Serial | 565 (50.45%) | 213 | 94 (67.14%) | 0 | 32.273 MHz | +9,013 ps | 5 / 78 / 282 |
| **V4** ([`v4/`](./v4/src/)) | 1-Bit Shared Bit-Serial | 509 (45.45%) | 217 | 86 (61.43%) | 0 | 30.986 MHz | +7,726 ps | 33 / 162 / 2,018 |
| **V5** ([`v5/`](./v5/src/)) | **1-Bit + 4k BRAM0 Slice + Merged FSM** | **229 (20.45%)** | **51** | **41 (29.29%)** | **1 (12.5%)** | **32.484 MHz** | **+9,215 ps** | **260 / 4,868 / 8,324** |

### Graphical Benchmarks & Real VCD Waveforms

![FPGA Resource Utilization](./docs/charts/clb_lut_comparison.svg)

![Post-Route Timing and Fmax](./docs/charts/timing_fmax_comparison.svg)

![Cycle Latency Comparison](./docs/charts/cycle_latency_comparison.svg)

![Real VCD Waveforms V1-V5](./docs/charts/waveforms_v1_v5.svg)

---

## 72-Bit SPI Protocol & Instruction Set

**Host → FPGA (`SPI_MOSI`, 72 bits):** `[71:64] CMD (8b)` | `[63:32] Operand A (32b)` | `[31:0] Operand B (32b)`  
**FPGA → Host (`SPI_MISO`, 72 bits):** `[71:64] STATUS (8b)` | `[63:32] Result / LO (32b)` | `[31:0] Aux / HI / Rem (32b)`

| `CMD` | Op | Description | Aux Output | Flags |
| :---: | :---: | :--- | :---: | :--- |
| `0x00` | `ADD` | `A + B` | `0` | `C, Z, N, V` |
| `0x01` | `SUB` | `A - B` | `0` | `C, Z, N, V` |
| `0x02`–`0x05` | `LOGIC` | `AND`, `OR`, `XOR`, `NOT (~A)` | `0` | `Z, N` |
| `0x06`–`0x07` | `SHIFT` | `SHL (A << 1)`, `SHR (A >> 1)` | `0` | `C, Z, N` |
| `0x08` | `ADC` | `A + B + Cin` | `0` | `C, Z, N, V` |
| `0x09` | `DIV` | Unsigned `A / B` | `A % B` | `Z, N, D` |
| `0x0A` | `MUL` | Unsigned `A × B` | `[63:32]` | `C, Z, N` |

---

## Real Hardware Verification (Vicharak Shrike-Lite · `COM4`)

Verified end-to-end on physical **Vicharak Shrike-Lite** hardware (`USB CDC COM4 → RP2040 → 72-bit SPI → ForgeFPGA`) using **FPGA ALU Studio**:

| Operation | `TX` Frame | `RX` Response | USB RTT |
| :--- | :--- | :--- | :---: |
| **`ADD` (`100 + 25`)** | `0x00,100,25` | `OK,0,125,0` | 10.42 ms |
| **`DIV` (`100 ÷ 25`)** | `0x09,100,25` | `OK,0,4,0` | 10.53 ms |
| **`MUL` (`100 × 25`)** | `0x0A,100,25` | `OK,0,2500,0` | 10.11 ms |

![Shrike-Lite Hardware Setup](./docs/hardware/hw_board_setup.jpg)

| `ADD` (`100 + 25 = 125`) | `DIV` (`100 ÷ 25 = 4`) | `MUL` (`100 × 25 = 2,500`) |
| :---: | :---: | :---: |
| ![ADD](./docs/hardware/hw_add_100_25.png) | ![DIV](./docs/hardware/hw_div_100_25.png) | ![MUL](./docs/hardware/hw_mul_100_25.png) |

**Hardware Demo Video:** [`docs/hardware/hw_demo.mp4`](./docs/hardware/hw_demo.mp4)

---

## Verification & Simulation (Icarus Verilog)

```powershell
# V2 End-to-End SPI Suite (13/13 PASS)
iverilog -g2012 -s main_tb -o v2.vvp v2/src/main.v v2/src/spi_slave.v v2/src/alu32_top.v v2/src/alu32.v v2/src/multiplier32.v v2/src/divider32.v v2/main_tb.v
vvp v2.vvp

# V3 8-Bit Byte-Serial Suite (1,192/1,192 PASS)
iverilog -g2012 -s alu32_v3_tb -o v3.vvp v3/src/alu32_top.v v3/alu32_v3_tb.v
vvp v3.vvp

# V4 1-Bit Bit-Serial Suite (1,200/1,200 PASS)
iverilog -g2012 -s alu32_v4_tb -o v4.vvp v4/src/alu32_top.v v4/alu32_v4_tb.v
vvp v4.vvp
```

---

## License

Copyright © 2026 **Rick Ghosh**. Licensed under the **MIT License with Original Hardware Attribution** — see [LICENSE](./LICENSE).

---

## Video Walkthrough

**Video Link:** *Coming Soon* — Full hardware demonstration and walkthrough on the Vicharak Shrike Lite will be linked here once published.
