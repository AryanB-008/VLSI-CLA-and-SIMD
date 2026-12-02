# 8-Bit SIMD-Reconfigurable Adder — Carry-Select on Three Frozen CLA_4BIT Cores

## Executive Engineering Summary

This document covers Part-II of the course project: an 8-bit adder that works either as one 8-bit adder (`SIMD_MODE = 0`) or as two independent 4-bit adders (`SIMD_MODE = 1`), built by **instantiating the Part-I 4-bit CLA (`CLA_4BIT`) unchanged**, in the netlist (subcircuits copied verbatim from `../netlists`) and in magic (the Part-I layout `CLA_4BIT.mag` and its leaf cells used as a frozen macro; MD5 checksums in `layout/mag/FROZEN_CLA_4BIT.md5`). The TSPC registers of Part-I are reused unchanged as well. Only the new SIMD cells were designed, sized and laid out here. Layout, extraction and verification are documented in [`SIMD_LAYOUT_REPORT.md`](SIMD_LAYOUT_REPORT.md).

**Architecture (carry-select across the nibble boundary):**
1. **CLA0** adds the low nibble `A[3:0] + B[3:0] + Cin` and produces the inter-block carry **C4**.
2. The high nibble is computed **twice, in parallel with CLA0**: **CLA1_0** with carry-in 0 and **CLA1_1** with carry-in `CIN1`. Five carry-select multiplexers (`SEL_MUX`, for S4..S7 and Cout) pick the right copy with C4, so after C4 settles only a select driver and a multiplexer remain on the critical path, instead of a whole CLA (as in the direct 8-bit CLA).
3. **Carry gating moved off the critical path:** the carry-gating cell (`CARRY_GATE`) produces `CIN1 = 1 AND NOT SIMD_MODE = NOT SIMD_MODE`, the carry-in of the speculative copy. In dual 4-bit mode both copies therefore add with carry-in 0 and hold the same value, so the multiplexers return `A_hi + B_hi + 0` whatever C4 is: the inter-block carry is forced to 0 exactly as the specification requires, but **no gate sits between C4 and the multiplexers**. The conventional placement (`SEL = C4 AND NOT MODE`, a NAND in the C4 path) was simulated for comparison and is 97.6 ps slower (§1.B).
4. **Select driver (`SEL_DRV`)** buffers C4 — a weak pass-gate output inside the frozen CLA0 — with two small inverter inputs only; `SEL_B` comes after one stage, `SEL` after two. `SEL` (= C4) also drives the `Cout_lo` output (carry of the low lane), so the C4 node itself carries no output load.
5. **Buffered multiplexer (`SEL_MUX`):** each data input passes two inverters before the transmission gate. The frozen CLA outputs are pass-gate nodes; a plain TG multiplexer would dump its output charge back into them (simulated: 569.9 ps vs 469.0 ps).
6. **Sizing** of the new cells by a 200-candidate random search plus coordinate descent (pre-layout, estimated wiring), then a **post-layout check with extraction in the loop** (every candidate laid out, extracted and simulated through the registers), which also chose the order of the three CLA macros.

### Key Results (all NGSPICE; schematic = netlists in `netlists/`, post-layout = magic-extracted layout)

| Metric | Schematic | Post-layout |
| --- | :---: | :---: |
| Item 4a: t_pd Cin → S7 (A = 0xFF, B = 0x00, MODE = 0), SIMD | 426.9 | **713.6** |
| Item 4a: t_pd Cin → S7, baseline direct 8-bit CLA | 659.0 | 1032.4 |
| Delay penalty Δt_pd = SIMD − baseline (ps / %) | -232.1 / -35.2 % | **-318.8 / -30.9 %** |
| Item 3: worst t_pd, MODE = 0 (Item-4a vector, all outputs) | 426.9 | 717.3 |
| Item 3: worst t_pd, MODE = 1 (Item-4a vector, all outputs) | 373.4 | 630.7 |
| Worst t_pd over the transition search, MODE = 0 / MODE = 1 (SIMD) | 730.5 / 634.5 | 1242.5 / 1060.5 |
| Worst t_pd over the transition search, baseline | 917.5 | 1438.5 |
| Highest clock, all structured vectors correct (SIMD, 2048 vectors, counting order) | 1.429 GHz | **0.909 GHz** |
| Highest clock, all structured vectors correct (baseline, 1024 vectors, counting order) | 1.250 GHz | 0.755 GHz |
| Transistors (registered adder): SIMD / baseline | 748 / 534 | LVS-matched |
| Layout area: SIMD adder / baseline adder (µm²) | — | 4758 / 3265 |
| Item 4b: P_avg (10 cycles, 0.755 GHz): baseline / SIMD m0 / SIMD m1 (mW) | — | 2.420 / 3.153 / 3.097 |
| Item 4b: power penalty (MODE = 0) | — | **30.3 %** |

The SIMD adder is **faster** than the direct 8-bit CLA it is compared against (negative delay penalty): reconfigurability is obtained from the multiplexers that the carry-select structure needs anyway. The price is area and power (a third CLA). Maximum clocks follow the Part-I convention (vector sets applied in binary counting order, results sampled at the output registers).

---

## 1. Architecture

### A. Block diagram and modes

```
            a[3:0] b[3:0] Cin           a[7:4] b[7:4]                 a[7:4] b[7:4]   MODE
                  |                          |                              |            |
              +-------+                 +---------+                    +---------+  +----------+
              | CLA0  |                 | CLA1_0  | Cin = 0            | CLA1_1  |<-|CARRY_GATE|
              +-------+                 +---------+                    +---------+  | NOT MODE |
             S[3:0]  C4                   H0[4:8]                        H1[4:8]    +----------+
                      |                      |                              |
                 +---------+  SEL, SEL_B  +-------------------------------------+
                 | SEL_DRV |------------->|   5 x SEL_MUX:  S[7:4], Cout = SEL ? H1 : H0
                 +---------+              +-------------------------------------+
                      |  SEL = C4
                   Cout_lo
```

| SIMD_MODE | CIN1 | CLA1_1 computes | Selected high result | Outputs |
| --- | :---: | :---: | :---: | :---: |
| 0 (8-bit) | 1 | A_hi + B_hi + 1 | C4 ? A_hi+B_hi+1 : A_hi+B_hi | {Cout, S[7:0]} = A + B + Cin; Cout_lo = C4 |
| 1 (2 x 4-bit) | 0 | A_hi + B_hi + 0 | A_hi + B_hi (both inputs equal) | {Cout_lo, S[3:0]} = A_lo + B_lo + Cin; {Cout, S[7:4]} = A_hi + B_hi |

The registered adder `SIMD_ADDER_8BIT` follows Fig. 1(i): 18 input registers (`a`, `b`, `cin`, `mode`), the combinational core, 10 output registers (`S[7:0]`, `Cout_lo`, `Cout`), single clock; it matches the module interface of `../SIMD_2CLA_CarryGate/Verilog/*/simd_adder_8bit.v` (the Verilog gates C4 in front of a single CLA1, see §1.C; the transistor design implements the same function with the carry-select structure above).

### B. Why carry-select, and why the gate is not on the C4 path (pre-layout comparison, same sizes)

| Core architecture | Cin → S4..S7/Cout (ps) | b4 → S4..S7/Cout (ps) |
| --- | :---: | :---: |
| Direct 8-bit CLA (baseline: C4 → CLA1 Cin) | 659.0 | 348.6 |
| Carry-select, gate in the select path (SEL = NAND/INV of C4, MODE) | 566.6 | 467.5 |
| Carry-select, gate in the select path, single NAND stage | 574.5 | 466.6 |
| Carry-select, gating on CIN1, unbuffered TG multiplexers | 569.9 | 476.9 |
| **Final: gating on CIN1, SEL_DRV + buffered SEL_MUX** | **469.0** | **466.2** |

Columns: worst 50%–50% delay to the high outputs for the Item-4a vector (Cin toggling, A = 0xFF, B = 0x00: the select path) and for b4 toggling with A_hi = 1111 (the data path through the upper CLA). Every output drives the 20λ/10λ inverter; estimated wiring 2–4 fF on C4/SEL/SEL_B (the post-layout extraction later measured 2–5 fF). Source: `layout/sim/arch_compare.json`.

### C. Why three CLAs (carry-select) instead of two CLAs with a carry gate

The straightforward reading of the specification is **two** CLA_4BIT instances with the carry-gating cell on the inter-block carry: `CIN1 = C4 AND (NOT SIMD_MODE)` feeding CLA1. This version was built and is kept in [`../SIMD_2CLA_CarryGate`](../SIMD_2CLA_CarryGate):

* `netlists/simd_core_8bit_2cla.spice`: transistor-level core. Two unchanged CLA_4BIT, with the Part-I `AND2` (6 T) plus an `INV` (2 T) as the carry gate. The testbench is identical to `baseline_core_8bit.spice` (Item-4a vector, 20λ/10λ loads).
* `Verilog/`: the behavioural 2-CLA SIMD adder used for Part III. It has testbenches and an LED and an oscilloscope top for the FPGA.

Same testbench, schematic, MODE = 0, Item-4a vector (Cin toggling, A = 0xFF, B = 0x00):

| Core | Cin → S7 t_pd (ps) | vs baseline | Core transistors |
| --- | :---: | :---: | :---: |
| Baseline direct 8-bit CLA (no gating) | 659.0 | — | 248 |
| 2 x CLA + AND carry gate (`SIMD_2CLA_CarryGate`) | 754.7 | +95.7 ps (+14.5 %) | 256 |
| **3 x CLA carry-select (this design)** | **426.9** | **-232.1 ps (-35.2 %)** | 440 |

The 2-CLA version puts the gate **in series with the critical carry**: C4 → AND2 → CLA1 carry chain → S7. That makes it slower than the baseline by one gate delay. After layout it can only be slower again, because the baseline alone measures 1032.4 ps post-layout and the gated version is the baseline plus a gate. The 3-CLA version computes the upper nibble for both carries while CLA0 is still working. The gate moves onto the static `CIN1` input, so only the select driver and one multiplexer follow C4. This turns the reconfiguration penalty that the specification asks to quantify into a **speed gain** (-30.9 % post-layout, §4.C).

The cost is a third CLA: +184 core transistors, about 30 % more power (§6) and 4758 vs 3265 µm² of layout. Speed was the primary target, and the CLA module is still used unchanged (as a frozen macro). The two required modes behave exactly as specified, so the 3-CLA carry-select design was submitted as the final Part-II design. The 2-CLA version is kept as the reference for the literal two-instance reading and for the FPGA implementation.

---

## 2. New cells: topology, sizing, Euler paths

All new devices use L = 0.18 µm (2λ) and widths that are integer multiples of λ; widths above 12λ (P) / 10λ (N) are folded in the layout. Junction areas/perimeters in the schematic netlists use the Part-I rule (contacted end 4λ × 5λ, shared 4λ × 6λ, stack-internal 0).

| Cell | Function | FETs | ΣW (µm) | Euler trails, P row | Euler trails, N row |
| --- | --- | :---: | :---: | --- | --- |
| `CARRY_GATE` | CIN1 = NOT MODE (carry-in of CLA1_1) | 2 | 1.62 | CIN1-MP_G-VDD | CIN1-MN_G-VSS |
| `SEL_DRV` | SEL = C4, SEL_B = NOT C4 | 6 | 5.04 | SEL_B-MP_B-VDD-MP_S_f0-SEL-MP_S_f1-VDD-MP_X-XB | SEL_B-MN_B-VSS-MN_S-SEL / VSS-MN_X-XB |
| `SEL_MUX` | Y = S ? D1 : D0, buffered data | 12 | 7.74 | D0_B-MPI0-VDD-MPR0_f0-D0_R-MPR0_f1-VDD-MPR1_f0-D1_R-MP1-Y-MP0-D0_R / D1_B-MPI1-VDD-MPR1_f1-D1_R | D0_B-MNI0-VSS-MNR0-D0_R-MN0-Y-MN1-D1_R-MNR1-VSS-MNI1-D1_B |

(`_f0/_f1` = the two fingers of a folded device. Consecutive devices on a trail share source/drain diffusion; stick diagrams in `stick_diagrams/`.)

### Sizing table

| Cell | Devices | P (µm) | N (µm) | Rationale |
| --- | --- | :---: | :---: | --- |
| CARRY_GATE | MP_G / MN_G | 1.08 | 0.54 | drives CLA1_1 carry-in: sets the mode-switch delay (§5.C) |
| SEL_DRV | MP_B / MN_B (SEL_B) | 0.9 | 0.54 | first stage on the weak C4 node: small input, low switching threshold |
| SEL_DRV | MP_X / MN_X (XB) | 0.54 | 0.36 | second C4 load kept minimal |
| SEL_DRV | MP_S / MN_S (SEL) | 1.8 | 0.9 | 5 multiplexers + Cout_lo register + ~5 fF wire (P folded 2 × 0.90) |
| SEL_MUX | MPI/MNI (data INV 1) | 0.54 | 0.36 | gate-only load on the CLA output |
| SEL_MUX | MPR/MNR (data INV 2) | 1.26 | 0.63 | drives the TG and the output load |
| SEL_MUX | MN0/MN1, MP0/MP1 (TG) | 0.54 | 0.54 | select devices; their gates are the SEL/SEL_B load |

### Sizing method

1. **Random search** (200 candidates over multiplexer style, select-driver style, `Cout_lo` source and 8 device-pair sizes). Objective: max(select path, data path) as in §1.B. Best candidate per structure:

| Mux style | Cout_lo from | Driver | Select path (ps) | Data path (ps) |
| --- | :---: | :---: | :---: | :---: |
| tgb | SEL net | i3 | 489.9 | 479.7 |
| tgb | SEL net | i2 | 497.7 | 477.2 |
| tgi | SEL net | i3 | 529.0 | 489.7 |
| tgb | C4 node | i3 | 548.8 | 492.9 |
| tgb | C4 node | i2 | 562.5 | 477.3 |
| tgi | SEL net | i2 | 570.4 | 487.0 |
| aoi | SEL net | i3 | 579.9 | 476.4 |
| tgi | C4 node | i3 | 593.6 | 496.4 |
| aoi | SEL net | i2 | 611.7 | 496.3 |
| tgi | C4 node | i2 | 616.7 | 505.4 |
| aoi | C4 node | i3 | 645.3 | 496.4 |
| aoi | C4 node | i2 | 661.9 | 476.5 |

   Styles: `tgb` two data inverters → TG; `tgi` data inverter → TG → output inverter; `aoi` AOI22 → inverter. Drivers: `i2` SEL = INV(SEL_B); `i3` SEL = INV(INV(C4)) (SEL_B net not loaded by the SEL chain).

2. **Coordinate descent** on finer λ steps: start → 489.9 ps, 0:drv_x → 482.9 ps, 0:drv_s → 480.2 ps, 0:mux_db → 477.1 ps, 1:mux → 472.8 ps, 1:mux_db → 469.0 ps.

3. **Post-layout check**: 16 candidates each laid out, DRC/LVS-checked, extracted and simulated through the registers on the critical transitions (relaxed clock; metric = latest arrival of any core output after the launching clock edge). Size changes of the multiplexer moved the metric by only 1392–1430 ps: the arrival is set by the frozen CLAs. The macro order mattered more: CLA1_0|CLA0|CLA1_1 1418 ps, CLA0|CLA1_0|CLA1_1 1404 ps, CLA1_0|CLA1_1|CLA0 1392 ps → order C (upper copies adjacent) and SEL_B inverter 0.90/0.54 µm were installed.

---

### Transistor-level schematics and block diagrams

Drawn from the final netlists in `netlists/` (W/L in µm, checked against the netlist connectivity); collected in [`simd_transistor_schematics.pdf`](simd_transistor_schematics.pdf).

![SIMD_CORE_8BIT block diagram](layout/images/schematics/blk_SIMD_CORE_8BIT.png)

![BASELINE_CORE_8BIT block diagram](layout/images/schematics/blk_BASELINE_CORE_8BIT.png)

![CARRY_GATE schematic](layout/images/schematics/sch_CARRY_GATE.png)

![SEL_DRV schematic](layout/images/schematics/sch_SEL_DRV.png)

![SEL_MUX schematic](layout/images/schematics/sch_SEL_MUX.png)

---

## 3. Netlist catalog (`netlists/`, each file standalone with its testbench)

| File | Top subcircuit | Contents |
| --- | --- | --- |
| `carry_gate.spice` | CARRY_GATE | carry-gating cell + MODE → CIN1 delay testbench |
| `sel_drv.spice` | SEL_DRV | select driver + C4 → SEL/SEL_B testbench |
| `sel_mux.spice` | SEL_MUX | carry-select multiplexer + select → Y testbench (20λ/10λ load) |
| `simd_core_8bit.spice` | SIMD_CORE_8BIT | Part-I CLA library (verbatim) + new cells + core, Item-4a testbench |
| `simd_adder_8bit_complete.spice` | SIMD_ADDER_8BIT | + TSPC registers (verbatim), clocked testbench |
| `baseline_core_8bit.spice` | BASELINE_CORE_8BIT | two CLA_4BIT, C4 wired into CLA1 Cin |
| `baseline_adder_8bit_complete.spice` | BASELINE_ADDER_8BIT | registered baseline |
| `compare_gated_select_core.spice` | SIMD_CORE_8BIT_GSEL | comparison only: gate in the C4 path (§1.B) |

The Part-I subcircuits are copied text-for-text from `../netlists`.

```spice
* SIMD carry-gating cell: CIN1 = NOT MODE (carry-in of the speculative carry-1 copy CLA1_1)
.subckt CARRY_GATE MODE CIN1 VDD VSS
MP_G    CIN1   MODE   VDD    VDD CMOSP W=1.08u L=0.18u AD=0.486p AS=0.486p PD=3.06u PS=3.06u
MN_G    CIN1   MODE   VSS    VSS CMOSN W=0.54u L=0.18u AD=0.243p AS=0.243p PD=1.98u PS=1.98u
.ends CARRY_GATE

* SIMD select driver (i3): SEL = C4, SEL_B = NOT C4
.subckt SEL_DRV C4 SEL SEL_B VDD VSS
MP_B    SEL_B  C4     VDD    VDD CMOSP W=0.90u L=0.18u AD=0.405p AS=0.405p PD=2.7u PS=2.7u
MN_B    SEL_B  C4     VSS    VSS CMOSN W=0.54u L=0.18u AD=0.243p AS=0.243p PD=1.98u PS=1.98u
MP_X    XB     C4     VDD    VDD CMOSP W=0.54u L=0.18u AD=0.243p AS=0.243p PD=1.98u PS=1.98u
MN_X    XB     C4     VSS    VSS CMOSN W=0.36u L=0.18u AD=0.162p AS=0.162p PD=1.62u PS=1.62u
MP_S    SEL    XB     VDD    VDD CMOSP W=1.80u L=0.18u AD=0.81p AS=0.81p PD=4.5u PS=4.5u
MN_S    SEL    XB     VSS    VSS CMOSN W=0.90u L=0.18u AD=0.405p AS=0.405p PD=2.7u PS=2.7u
.ends SEL_DRV

* SIMD carry-select multiplexer (tgb): Y = S ? D1 : D0
.subckt SEL_MUX D0 D1 S S_B Y VDD VSS
MPI0    D0_B   D0     VDD    VDD CMOSP W=0.54u L=0.18u AD=0.243p AS=0.243p PD=1.98u PS=1.98u
MNI0    D0_B   D0     VSS    VSS CMOSN W=0.36u L=0.18u AD=0.162p AS=0.162p PD=1.62u PS=1.62u
MPI1    D1_B   D1     VDD    VDD CMOSP W=0.54u L=0.18u AD=0.243p AS=0.243p PD=1.98u PS=1.98u
MNI1    D1_B   D1     VSS    VSS CMOSN W=0.36u L=0.18u AD=0.162p AS=0.162p PD=1.62u PS=1.62u
MPR0    D0_R   D0_B   VDD    VDD CMOSP W=1.26u L=0.18u AD=0.567p AS=0.567p PD=3.42u PS=3.42u
MNR0    D0_R   D0_B   VSS    VSS CMOSN W=0.63u L=0.18u AD=0.2835p AS=0.2835p PD=2.16u PS=2.16u
MPR1    D1_R   D1_B   VDD    VDD CMOSP W=1.26u L=0.18u AD=0.567p AS=0.567p PD=3.42u PS=3.42u
MNR1    D1_R   D1_B   VSS    VSS CMOSN W=0.63u L=0.18u AD=0.2835p AS=0.2835p PD=2.16u PS=2.16u
MN0     D0_R   S_B    Y      VSS CMOSN W=0.54u L=0.18u AD=0.243p AS=0.2916p PD=1.98u PS=2.16u
MP0     D0_R   S      Y      VDD CMOSP W=0.54u L=0.18u AD=0.243p AS=0.2916p PD=1.98u PS=2.16u
MN1     D1_R   S      Y      VSS CMOSN W=0.54u L=0.18u AD=0.243p AS=0p PD=1.98u PS=0u
MP1     D1_R   S_B    Y      VDD CMOSP W=0.54u L=0.18u AD=0.243p AS=0p PD=1.98u PS=0u
.ends SEL_MUX

* 8-bit SIMD-reconfigurable carry-select core (3 x CLA_4BIT, unchanged), architecture cs
.subckt SIMD_CORE_8BIT a0 a1 a2 a3 a4 a5 a6 a7 b0 b1 b2 b3 b4 b5 b6 b7 Cin MODE
+ S0 S1 S2 S3 S4 S5 S6 S7 Cout_lo Cout VDD VSS
* low nibble: CLA0; carry out C4 (= Cout_lo, the low-lane carry in dual 4-bit mode)
XCLA0  a0 a1 a2 a3 b0 b1 b2 b3 Cin S0 S1 S2 S3 C4 VDD VSS CLA_4BIT
* high nibble computed for both possible carries, in parallel with CLA0
XCLA1_0 a4 a5 a6 a7 b4 b5 b6 b7 VSS H0_S4 H0_S5 H0_S6 H0_S7 H0_C8 VDD VSS CLA_4BIT
XCLA1_1 a4 a5 a6 a7 b4 b5 b6 b7 CIN1 H1_S4 H1_S5 H1_S6 H1_S7 H1_C8 VDD VSS CLA_4BIT
* carry-gating cell: CIN1 = NOT MODE (MODE = 1: both copies add with carry-in 0 -> inter-block carry = 0)
XGATE MODE CIN1 VDD VSS CARRY_GATE
* select driver: SEL = C4, SEL_B = NOT C4 (SEL is also the Cout_lo output)
XSEL C4 Cout_lo SEL_B VDD VSS SEL_DRV
* carry-select multiplexers
XMUX4 H0_S4 H1_S4 Cout_lo SEL_B S4 VDD VSS SEL_MUX
XMUX5 H0_S5 H1_S5 Cout_lo SEL_B S5 VDD VSS SEL_MUX
XMUX6 H0_S6 H1_S6 Cout_lo SEL_B S6 VDD VSS SEL_MUX
XMUX7 H0_S7 H1_S7 Cout_lo SEL_B S7 VDD VSS SEL_MUX
XMUXC H0_C8 H1_C8 Cout_lo SEL_B Cout VDD VSS SEL_MUX
.ends SIMD_CORE_8BIT
```

---

## 4. Delay characterisation (Part-II items 3 and 4a)

Combinational cores, ideal input sources with 50 ps edges, every output loaded by the 20λ/10λ inverter, 50%–50% delays (data `layout/sim/core_timing.json`).

### A. Item-4a vector (A = 0xFF, B = 0x00, Cin toggling)

**Schematic** (Cin↑ / Cin↓ delay in ps):

| Design | S0 | S1 | S2 | S3 | S4 | S5 | S6 | S7 | Cout_lo | Cout | t_pd |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| SIMD, MODE 0 | 54 / 78 | 112 / 208 | 233 / 315 | 313 / 318 | 412 / 427 | 412 / 427 | 412 / 427 | 412 / 427 | 375 / 376 | 406 / 370 | **426.9** |
| SIMD, MODE 1 | 54 / 78 | 112 / 208 | 233 / 315 | 313 / 318 | static | static | static | static | 372 / 373 | static | **373.4** |
| Baseline | 54 / 78 | 112 / 208 | 234 / 315 | 313 / 317 | 378 / 396 | 448 / 520 | 576 / 622 | 659 / 617 | — | 588 / 532 | **659.0** |

**Post-layout** (Cin↑ / Cin↓ delay in ps):

| Design | S0 | S1 | S2 | S3 | S4 | S5 | S6 | S7 | Cout_lo | Cout | t_pd |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| SIMD, MODE 0 | 62 / 106 | 164 / 333 | 357 / 490 | 466 / 473 | 699 / 717 | 700 / 717 | 700 / 717 | 698 / 714 | 634 / 613 | 714 / 636 | **717.3** |
| SIMD, MODE 1 | 62 / 106 | 164 / 333 | 357 / 490 | 466 / 473 | static | static | static | static | 631 / 610 | static | **630.7** |
| Baseline | 56 / 105 | 148 / 329 | 329 / 479 | 431 / 456 | 553 / 582 | 721 / 784 | 929 / 928 | 1032 / 911 | — | 928 / 772 | **1032.4** |

In MODE 1 the high outputs stay constant (A_hi + B_hi = 1111, no carry), as required: C4 still toggles the select lines, but both multiplexer inputs are equal.

### B. Worst-case transition search

The Item-4a vector is not the slowest transition of a CLA. For each core ~370 transitions (Item-4a toggles, carry-chain stress patterns, every operand bit toggled alone on four backgrounds, 240 random pairs) were applied every 3 ns and the time of the **last** 50% crossing of every output was recorded (final values checked).

| Netlist | Design | Transitions | Wrong final values | Worst t_pd (ps) | Output | (A, B, Cin) transition |
| --- | :---: | :---: | :---: | :---: | :---: | :---: |
| pre | SIMD, MODE 0 | 387 | 0 | **730.5** | S7 | ['0x1e', '0x12', 0] → ['0x7b', '0xf', 1] |
| pre | SIMD, MODE 1 | 387 | 0 | **634.5** | S7 | ['0x86', '0x9b', 1] → ['0x3c', '0x56', 1] |
| pre | Baseline | 387 | 0 | **917.5** | S7 | ['0xf0', '0x0', 0] → ['0x8f', '0x70', 1] |
| post | SIMD, MODE 0 | 387 | 0 | **1242.5** | S7 | ['0x1e', '0x12', 0] → ['0x7b', '0xf', 1] |
| post | SIMD, MODE 1 | 387 | 0 | **1060.5** | Cout_lo | ['0xf0', '0x0', 0] → ['0x8f', '0x70', 1] |
| post | Baseline | 387 | 0 | **1438.5** | S7 | ['0xf0', '0x0', 0] → ['0x8f', '0x70', 1] |

The slowest transitions are operand changes that make the frozen CLA ripple its carry from the operands (e.g. A_lo 0000 → 1111 with Cin = 1: CLA0's C4 settles late), followed by the select/multiplexer path; in the baseline the same late C4 then still has to ripple through CLA1.

### C. Item 4a: delay penalty of reconfigurability

| Netlist | Baseline t_pd Cin→S7 (ps) | SIMD t_pd Cin→S7 (ps) | Δt_pd (ps) | Delay penalty |
| --- | :---: | :---: | :---: | :---: |
| pre | 659.0 | 426.9 | -232.1 | -35.2 % |
| post | 1032.4 | 713.6 | -318.8 | -30.9 % |

Negative = the reconfigurable adder is faster than the direct 8-bit CLA.

---

## 5. Registered adders: maximum clock and functional verification

The 2^18 input space cannot be simulated exhaustively post-layout, so the vector sets are built from the structure (results `layout/sim/brute8.json`), each 512 vectors:

* `lo` — all 512 (A_lo, B_lo, Cin) with A_hi = 1111, B_hi = 0000, MODE 0: CLA0 exhaustively; every change of C4 flips S4..S7 and Cout.
* `hi` — all 256 (A_hi, B_hi) × carry c, low lane = 1111 + 0000 + c (so C4 = c), MODE 0: the upper copies, multiplexers and the carry into the high nibble.
* `lo1`, `hi1` — the same in MODE 1 (the high lane must ignore C4).

**Vector order.** Every set is applied in binary counting order of its 9-bit word {x, y, c} (c toggles on every vector), as in Part-I.

Timing as Part-I: inputs change 0.4 T before clock edge k, are captured at edge k, the result is captured by the output registers at edge k + 1 and checked just before edge k + 2 (valid levels < 0.2 VDD / > 0.8 VDD).

**SIMD_ADDER_8BIT, schematic, counting order** — all structured vectors correct up to **1.429 GHz** (T = 700 ps); first failing period 650 ps.

| T (ps) | f (GHz) | lo | hi | lo1 | hi1 | total errors | P_avg (mW) |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 900 | 1.111 | 0/512 | 0/512 | 0/512 | 0/512 | 0/2048 | 1.755 |
| 800 | 1.250 | 0/512 | 0/512 | 0/512 | 0/512 | 0/2048 | 1.962 |
| 750 | 1.333 | 0/512 | 0/512 | 0/512 | 0/512 | 0/2048 | 2.087 |
| 700 | 1.429 | 0/512 | 0/512 | 0/512 | 0/512 | 0/2048 | 2.230 |
| 650 | 1.538 | 0/512 | 0/512 | 0/512 | 2/512 | 2/2048 | 2.395 |

Random set at T = 700 ps: 14/512 errors (first failing vectors [[138, 242, 0, 0], [214, 189, 1, 0], [99, 122, 1, 0]]).

**BASELINE_ADDER_8BIT, schematic, counting order** — all structured vectors correct up to **1.250 GHz** (T = 800 ps); first failing period 750 ps.

| T (ps) | f (GHz) | lo | hi | lo1 | hi1 | total errors | P_avg (mW) |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 1100 | 0.909 | 0/512 | 0/512 | — | — | 0/1024 | 1.295 |
| 1000 | 1.000 | 0/512 | 0/512 | — | — | 0/1024 | 1.416 |
| 950 | 1.053 | 0/512 | 0/512 | — | — | 0/1024 | 1.487 |
| 900 | 1.111 | 0/512 | 0/512 | — | — | 0/1024 | 1.565 |
| 850 | 1.176 | 0/512 | 0/512 | — | — | 0/1024 | 1.650 |
| 800 | 1.250 | 0/512 | 0/512 | — | — | 0/1024 | 1.748 |
| 750 | 1.333 | 5/512 | 16/512 | — | — | 21/1024 | 1.859 |

Random set at T = 800 ps: 10/512 errors (first failing vectors [[109, 19, 0, 0], [73, 60, 1, 0], [138, 242, 0, 0]]).

**SIMD_ADDER_8BIT, post-layout, counting order** — all structured vectors correct up to **0.909 GHz** (T = 1100 ps); first failing period 1075 ps.

| T (ps) | f (GHz) | lo | hi | lo1 | hi1 | total errors | P_avg (mW) |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 1200 | 0.833 | 0/512 | 0/512 | 0/512 | 0/512 | 0/2048 | 1.925 |
| 1100 | 0.909 | 0/512 | 0/512 | 0/512 | 0/512 | 0/2048 | 2.088 |
| 1075 | 0.930 | 0/512 | 8/512 | 0/512 | 8/512 | 16/2048 | 2.136 |
| 1050 | 0.952 | 0/512 | 8/512 | 0/512 | 8/512 | 16/2048 | 2.182 |

Random set at T = 1100 ps: 20/512 errors (first failing vectors [[73, 60, 1, 0], [138, 242, 0, 0], [214, 189, 1, 0]]).

**BASELINE_ADDER_8BIT, post-layout, counting order** — all structured vectors correct up to **0.755 GHz** (T = 1325 ps); first failing period 1300 ps.

| T (ps) | f (GHz) | lo | hi | lo1 | hi1 | total errors | P_avg (mW) |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 1500 | 0.667 | 0/512 | 0/512 | — | — | 0/1024 | 1.380 |
| 1400 | 0.714 | 0/512 | 0/512 | — | — | 0/1024 | 1.470 |
| 1350 | 0.741 | 0/512 | 0/512 | — | — | 0/1024 | 1.520 |
| 1325 | 0.755 | 0/512 | 0/512 | — | — | 0/1024 | 1.546 |
| 1300 | 0.769 | 0/512 | 16/512 | — | — | 16/1024 | 1.574 |

Random set at T = 1325 ps: 7/512 errors (first failing vectors [[109, 19, 0, 0], [73, 60, 1, 0], [158, 228, 1, 0]]).

### C. Per-mode limits and mode switching

| Netlist | Operation | Pass T (ps) | First fail T (ps) | Verified f (GHz) |
| --- | :---: | :---: | :---: | :---: |
| pre | MODE 0 (8-bit), sets lo + hi | 650 | not reached | 1.538 |
| pre | MODE 1 (2 x 4-bit), sets lo1 + hi1 | 700 | 650 | 1.429 |
| pre | MODE flipping every cycle (set msw) | 850 | 800 | 1.176 |
| post | MODE 0 (8-bit), sets lo + hi | 1100 | 1075 | 0.909 |
| post | MODE 1 (2 x 4-bit), sets lo1 + hi1 | 1100 | 1075 | 0.909 |
| post | MODE flipping every cycle (set msw) | 1400 | 1350 | 0.714 |

Set `msw`: MODE toggles on every vector while the low lane is 1111 + 0001 (C4 = 1), so the high result alternates between A_hi + B_hi + 1 and A_hi + B_hi on every clock (all 256 (A_hi, B_hi) x both modes): the mode can be changed on any clock edge at this rate with no idle cycle.

Combinational mode-switch delay of the core (MODE 0 → 1 / 1 → 0 with A = 0xFF, B = 0x01, Cin = 0, so {Cout, S} switches between 0x100 and 0x0F0; last 50 % crossing; `layout/sim/mode_switch.json`). Path: CARRY_GATE → CLA1_1 carry-in → CLA1_1 sum → SEL_MUX:

| Netlist | S4 | S5 | S6 | S7 | Cout | Worst (ps) |
| --- | :---: | :---: | :---: | :---: | :---: | :---: |
| pre | 258 / 252 | 367 / 311 | 475 / 430 | 476 / 504 | 393 / 418 | **504.2** |
| post | 436 / 430 | 707 / 580 | 807 / 741 | 789 / 857 | 685 / 748 | **856.8** |

The carry-gating inverter was first sized minimal (it is off the 8-bit critical path); this measurement made it 1.08/0.54 µm (pre-layout mode switch 569 → 504 ps; larger sizes gain < 8 ps). Placement and routing were unchanged by the resize.

### D. Notes on the verified clock

* The SIMD adder clock is limited by the frozen CLA operand paths plus one multiplexer, the baseline by the C4 ripple through a second CLA.

### E. Item-10-style bound

| Netlist | Design | t_pd Item 4a (ps) | f = 1/(t_pd+t_su+t_h) (GHz) | t_pd search (ps) | f (GHz) |
| --- | :---: | :---: | :---: | :---: | :---: |
| pre | SIMD | 426.9 | 2.155 | 730.5 | 1.303 |
| pre | Baseline | 659.0 | 1.436 | 917.5 | 1.047 |
| post | SIMD | 717.3 | 1.316 | 1242.5 | 0.778 |
| post | Baseline | 1032.4 | 0.930 | 1438.5 | 0.675 |

t_setup = 0.0 ps (clamped at 0), t_hold = 42.8 ps post-layout (37.2 ps schematic): Part-I TSPC registers, unchanged (Part-I `layout/sim/final_metrics.json`).

---

## 6. Power, energy and EDP (Part-II items 4b, 4c)

Average power over **10 clock cycles** after 2 warm-up cycles, the same 12 pseudo-random (A, B, Cin) vectors for all three cases (data `layout/sim/power8.json`). *Adder* = registered adders (registers + core); *core* = combinational cores alone, ideal inputs, same vectors and period.

**Schematic, T = 800 ps (1.250 GHz)** (mW):

| View | P baseline | P SIMD mode 0 | P SIMD mode 1 | Penalty mode 0 | Penalty mode 1 |
| --- | :---: | :---: | :---: | :---: | :---: |
| adder | 2.651 | 3.422 | 3.355 | 29.1 % | 26.6 % |
| core | 0.812 | 1.336 | 1.282 | 64.5 % | 57.8 % |

Item 4c (adder power, Item-4a t_pd):

| Design | t_pd (ps) | P_avg (mW) | PDP (fJ) | EDP = P·t_pd² (J·s) |
| --- | :---: | :---: | :---: | :---: |
| Baseline | 659.0 | 2.651 | 1746.7 | 1.151e-21 |
| SIMD, mode 0 | 426.9 | 3.422 | 1461.0 | 6.237e-22 |

**Schematic, T = 700 ps (1.429 GHz)** (mW):

| View | P baseline | P SIMD mode 0 | P SIMD mode 1 | Penalty mode 0 | Penalty mode 1 |
| --- | :---: | :---: | :---: | :---: | :---: |
| adder | 3.002 | 3.900 | 3.810 | 29.9 % | 26.9 % |
| core | 0.914 | 1.526 | 1.463 | 67.0 % | 60.2 % |

Item 4c (adder power, Item-4a t_pd):

| Design | t_pd (ps) | P_avg (mW) | PDP (fJ) | EDP = P·t_pd² (J·s) |
| --- | :---: | :---: | :---: | :---: |
| Baseline | 659.0 | 3.002 | 1978.5 | 1.304e-21 |
| SIMD, mode 0 | 426.9 | 3.900 | 1664.9 | 7.108e-22 |

**Post-layout, T = 1400 ps (0.714 GHz)** (mW):

| View | P baseline | P SIMD mode 0 | P SIMD mode 1 | Penalty mode 0 | Penalty mode 1 |
| --- | :---: | :---: | :---: | :---: | :---: |
| adder | 2.308 | 2.995 | 2.942 | 29.8 % | 27.4 % |
| core | 0.711 | 1.186 | 1.141 | 66.7 % | 60.4 % |

Item 4c (adder power, Item-4a t_pd):

| Design | t_pd (ps) | P_avg (mW) | PDP (fJ) | EDP = P·t_pd² (J·s) |
| --- | :---: | :---: | :---: | :---: |
| Baseline | 1032.4 | 2.308 | 2383.0 | 2.460e-21 |
| SIMD, mode 0 | 713.6 | 2.995 | 2137.3 | 1.525e-21 |

**Post-layout, T = 1325 ps (0.755 GHz)** (mW):

| View | P baseline | P SIMD mode 0 | P SIMD mode 1 | Penalty mode 0 | Penalty mode 1 |
| --- | :---: | :---: | :---: | :---: | :---: |
| adder | 2.420 | 3.153 | 3.097 | 30.3 % | 28.0 % |
| core | 0.749 | 1.252 | 1.205 | 67.1 % | 60.8 % |

Item 4c (adder power, Item-4a t_pd):

| Design | t_pd (ps) | P_avg (mW) | PDP (fJ) | EDP = P·t_pd² (J·s) |
| --- | :---: | :---: | :---: | :---: |
| Baseline | 1032.4 | 2.420 | 2498.0 | 2.579e-21 |
| SIMD, mode 0 | 713.6 | 3.153 | 2250.3 | 1.606e-21 |

**Post-layout, T = 1100 ps (0.909 GHz)** (mW):

| View | P baseline | P SIMD mode 0 | P SIMD mode 1 | Penalty mode 0 | Penalty mode 1 |
| --- | :---: | :---: | :---: | :---: | :---: |
| adder | 2.862 | 3.760 | 3.686 | 31.4 % | 28.8 % |
| core | 0.887 | 1.506 | 1.449 | 69.8 % | 63.5 % |

Item 4c (adder power, Item-4a t_pd):

| Design | t_pd (ps) | P_avg (mW) | PDP (fJ) | EDP = P·t_pd² (J·s) |
| --- | :---: | :---: | :---: | :---: |
| Baseline | 1032.4 | 2.862 | 2954.2 | 3.050e-21 |
| SIMD, mode 0 | 713.6 | 3.760 | 2683.1 | 1.915e-21 |

The power penalty is dominated by the third CLA (124 transistors switching with the upper operands) and the extra registers (`mode`, `Cout_lo`); the carry-gating cell itself is a 2-transistor inverter on a static control signal. In MODE 1 the select lines still follow C4 but the multiplexer outputs do not move.

---

## 7. Transistor counts and gate width

| Subcircuit | Transistors | ΣW (µm) |
| --- | :---: | :---: |
| `CARRY_GATE` | 2 | 1.62 |
| `SEL_DRV` | 6 | 5.04 |
| `SEL_MUX` | 12 | 7.74 |
| `CLA_4BIT` | 124 | 83.16 |
| `TSPC_DFF_IN` | 11 | 9.72 |
| `TSPC_DFF_OUT` | 11 | 8.46 |
| `SIMD_CORE_8BIT` | 440 | 294.84 |
| `BASELINE_CORE_8BIT` | 248 | 166.32 |
| `SIMD_ADDER_8BIT` | 748 | 554.40 |
| `BASELINE_ADDER_8BIT` | 534 | 407.70 |

New transistors in the SIMD core: 68 (CARRY_GATE 2 + SEL_DRV 6 + 5 × SEL_MUX 12); the rest are three unchanged CLA_4BIT (3 × 124). Registered SIMD adder: + 18 × 11 + 10 × 11 register transistors. Test loads (20λ/10λ inverters) are not counted.


## 8. Simulation plots (Part-II items 3, 4a, 4b)

All plots are NGSPICE waveforms of the netlists of section 3 (schematic) and of the magic-extracted layouts (post-layout); every output drives the 20λ/10λ inverter.

### A. Item 3 - SIMD core, both modes (A = 0xFF, B = 0x00, Cin toggling)

MODE = 0: the carry of the low nibble selects the upper result, S7..S4 and Cout switch with Cin. MODE = 1: the upper lane is independent of the lower carry: S7..S4 and Cout stay constant while Cout_lo (the carry of the low lane) still switches. Delays in section 4.A.

![mode 0 post](layout/images/plots/q2_3_simd_core_mode0_post.png)

![mode 1 post](layout/images/plots/q2_3_simd_core_mode1_post.png)

![mode 0 pre](layout/images/plots/q2_3_simd_core_mode0_pre.png)

![mode 1 pre](layout/images/plots/q2_3_simd_core_mode1_pre.png)

### B. Item 4a - delay penalty: Cin → S7, baseline direct 8-bit CLA vs SIMD adder (MODE = 0)

Same vector and loads for both cores; the zoom shows Cin rising. S7 of the SIMD adder settles before S7 of the baseline (negative delay penalty, section 4.C).

![4a post](layout/images/plots/q2_4a_delay_penalty_post.png)

![4a post zoom](layout/images/plots/q2_4a_delay_penalty_post_zoom.png)

![4a pre](layout/images/plots/q2_4a_delay_penalty_pre.png)

![4a pre zoom](layout/images/plots/q2_4a_delay_penalty_pre_zoom.png)

### C. Item 4b - power over 10 clock cycles (post-layout, registered adders)

Supply power of the three cases over the 10 measured clock cycles (same 12 vectors, 2 warm-up cycles, section 6): instantaneous power and the running average, whose end value is P_avg.

| Clock | P_avg baseline (mW) | P_avg SIMD MODE 0 (mW) | P_avg SIMD MODE 1 (mW) |
| :---: | :---: | :---: | :---: |
| 0.755 GHz (1325 ps) | 2.420 | 3.154 | 3.098 |
| 0.909 GHz (1100 ps) | 2.862 | 3.760 | 3.686 |

![running average 1325 ps](layout/images/plots/q2_4b_power_running_avg_1325ps.png)

![baseline 1325 ps](layout/images/plots/q2_4b_power_baseline_1325ps.png)

![simd_mode0 1325 ps](layout/images/plots/q2_4b_power_simd_mode0_1325ps.png)

![simd_mode1 1325 ps](layout/images/plots/q2_4b_power_simd_mode1_1325ps.png)

![running average 1100 ps](layout/images/plots/q2_4b_power_running_avg_1100ps.png)

![baseline 1100 ps](layout/images/plots/q2_4b_power_baseline_1100ps.png)

![simd_mode0 1100 ps](layout/images/plots/q2_4b_power_simd_mode0_1100ps.png)

![simd_mode1 1100 ps](layout/images/plots/q2_4b_power_simd_mode1_1100ps.png)

