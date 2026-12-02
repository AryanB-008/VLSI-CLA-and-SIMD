# 4-Bit CLA Adder — 2+2 Hierarchical Carry-Select 11T TSPC Architecture

## Executive Engineering Summary
This report presents the complete, verified design, layout, simulation characterization and transistor-level implementation of the 4-bit pipelined Carry Look-Ahead Adder (CLA) in the TSMC 180nm CMOS process node ($V_{DD} = 1.80\,\text{V}$, $\lambda = 0.09\,\mu\text{m}$) using MOSIS SCN6M_DEEP design rules. The physical layout, post-layout extraction and the full verification flow are documented in [`LAYOUT_REPORT.md`](LAYOUT_REPORT.md).

The architecture employs an optimized **2+2 Hierarchical Carry-Select** topology combining:
1. **Direct Rebalanced AOI321 Carry Generation for $C_2$:** The midpoint carry $C_2$ is computed directly from primary carry-in $C_{in} = C_0$ in a single static CMOS stage ($C_2 = G_1 + P_1 G_0 + P_1 P_0 C_0$), eliminating the lower nibble carry ripple ($C_{in} \to C_1 \to C_2$). Stack devices are sized via logical effort ($W_p = 1.98\,\mu\text{m}$, $W_n = 0.90\,\mu\text{m}$); in the pull-down network the $C_{in}$ transistor sits next to the output (shortest path for the late carry input), and the inverter that produces $C_2$ is kept at $W_p/W_n = 1.08/0.54\,\mu\text{m}$ so that it loads the heavily loaded $\overline{C_2}$ node as little as possible.
2. **Speculative Carry-Select Evaluation for the Upper Nibble:** Hypotheses for $C_3, C_4$ and upper sums ($S_2, S_3$) assuming $C_2 = 0$ and $C_2 = 1$ are computed concurrently with $C_2$ propagation. 4T transmission-gate multiplexers (`MUX21_TG`) driven by complementary carry lines ($C_2, C_{2,B}$) resolve the final outputs in a single MUX delay.
3. **Carry Multiplexing Before Sum XOR ($S_3$):** Pre-multiplexing speculative carry $C_3$ into a single 8T transmission-gate XOR removes 8 redundant transistors from the upper sum logic.
4. **Bit-1 Inverter Pruning (A3 Optimization):** Midpoint carry $C_1$ uses a 6T raw AOI21 stage (`CARRY_STAGE_6T`), passing $\overline{C_1}$ directly into a complementary transmission-gate XOR (`XOR2_FROM_CB`), eliminating 2 inverters.
5. **Gate-Only Carry Steering for $S_2$ (A1 Optimization):** $S_2$ multiplexing connects $C_2 / C_{2,B}$ strictly to MOSFET gates, so the select line carries no conduction current. Both data inputs of the $S_2$ multiplexer are restored inverter outputs ($S_{2,1} = \overline{P_2}$ and $S_{2,0} = \overline{S_{2,1}}$), so the multiplexer never has to charge its output through the pass-transistor $P_2$ net.
6. **Post-Layout-Driven Register and P/G Sizing:** The input registers (`TSPC_DFF_IN`) use $0.90\,\mu\text{m}$ evaluation stacks (`MN1`–`MN4`), a $1.44\,\mu\text{m}$ `MP3` and a $1.62/0.90\,\mu\text{m}$ output buffer, and the joint P/G cells use $0.72\,\mu\text{m}$ transmission gates and a $0.90\,\mu\text{m}$ generate pass gate. These sizes were chosen from post-layout simulation: they shorten the register clock-to-Q and hold time and drive the real wiring capacitance of the critical operand → P/G → $C_2$ path (see §6).
7. **TSPC Output Drive Sizing (S3 Optimization):** Output buffer in `TSPC_DFF_OUT` (`MP_INV` $1.08\,\mu\text{m}$, `MN_INV` $0.54\,\mu\text{m}$) drives the mandatory $W_p / W_n = 20\lambda / 10\lambda$ external load; its evaluation stacks (`MN1`–`MN4` $0.90\,\mu\text{m}$, `MP3` $1.08\,\mu\text{m}$) are sized for a short hold time.
8. **Joint 11T Propagate & Generate Blocks (`PG_JOINT_11T`):** Transistor-sharing cells eliminate duplicate input inverters, saving 12 transistors across 4 bits.
9. **Strict True Single-Phase Clock (TSPC) Network:** All 14 sequential boundary registers use positive-edge triggered 11T TSPC D-flip-flops on a single clock wire (`CLK` only).

Every component in the design hierarchy has its own dedicated, standalone SPICE netlist in the [`netlists`](netlists) directory and its own magic layout in [`layout/mag_v3`](layout/mag_v3). Full junction parasitics (`AD, AS, PD, PS`) based on MOSIS SCN6M_DEEP rules are included on every transistor of the schematic netlists; the post-layout netlists carry the exact drawn values plus all wiring capacitances.

**Plots and per-block verification.** All simulation plots (NGSPICE, titled per plot) are in [`LAYOUT_REPORT.md`](LAYOUT_REPORT.md) sections 1.6-1.12: floor plan and measured pitches (Item 7), exhaustive functional simulation of every block (Item 3), schematic vs post-layout simulation of every laid-out block (Item 5), flip-flop waveforms and setup/hold sweeps (Item 4), complete-adder waveforms at the maximum verified clock (Items 6, 8, 10), critical-path waveforms (Item 9) and supply power (Item 11).

The standalone combinational 4-bit CLA module ([`CLA_4BIT`](netlists/cla_4bit.spice)) features an explicit, accessible $C_{in}$ port for Part-II of the Course Project (SIMD-reconfigurable 8-bit adder design).

---

### Key Results (schematic and post-layout; all from NGSPICE, measurement methods in §2)

| Metric | Schematic (pre-layout) | **Post-layout (extracted)** |
| :--- | :---: | :---: |
| Worst-case delay $t_{pd,max}$ (Item 9) | **308.2 ps** (S2, after $C_0\downarrow$) | **455.5 ps** (S2, after $C_0\downarrow$) |
| $f_{max} = 1/(t_{pd,max} + t_{setup} + t_{hold})$ (Item 10) | 2.896 GHz | **2.007 GHz** |
| Highest clock with all 512 vectors correct (counting order) | **1.923 GHz** | **1.333 GHz** |
| $P_{avg}$ at that clock | 1.395 mW | 1.420 mW |
| PDP $= P_{avg}\times t_{pd,max}$ | 429.9 fJ | 646.6 fJ |
| EDP $= P_{avg}\times t_{pd,max}^2$ | 1.325e-22 J·s | 2.945e-22 J·s |
| Transistors | 278 (+10 test-load) | 278, LVS-matched |
| Total gate width | 212.94 µm (core 83.16 µm) | — |
| Layout area | — | 43.38 µm × 35.73 µm = 1550 µm² (DRC 0) |

1. **Critical path:** under the Item-9 vector ($A = 1111_2$, $B = 0000_2$, $C_0$ toggling, 20λ/10λ loads on every output) the slowest output is a **sum bit**, not $C_4$: S2, after $C_0\downarrow$ at 308.2 ps schematic and S2, after $C_0\downarrow$ at 455.5 ps post-layout. $C_4$ itself takes 220.5 ps (schematic) / 342.8 ps (post-layout).
2. **Maximum frequency:** the Item-10 formula gives 2.896 GHz (schematic) and 2.007 GHz (post-layout). The formula omits the input-register clock-to-Q and the operand-transition paths, so it is an upper bound: at those clocks the exhaustive check fails. The design is verified error-free (512/512 vectors applied in counting order, results sampled at the output-register boundary as in Fig. 1(iii)) up to **1.923 GHz schematic** and **1.333 GHz post-layout**, above the $\geq 1\,\text{GHz}$ target.
3. **Exhaustive verification:** all 512 combinations of $A, B \in [0..15]$, $C_{in} \in \{0,1\}$, applied in binary counting order of $\{A, B, C_{in}\}$, pass at every clock up to the verified maximum, schematic and post-layout. (`LAYOUT_REPORT.md` §7).

---

## 1. Stage-by-Stage Circuit Design Style & Transistor Sizing Methodology

### A. Transistor Sizing Methodology & Governing Principles

All transistor dimensions ($W, L$) were determined by balancing drive current, parasitic junction capacitance, noise margin and physical layout efficiency:
1. **Mobility Compensation ($\mu_n / \mu_p \approx 2.2$ in TSMC 180nm):** PMOS devices are sized proportionally wider in critical carry buffers and inverters to balance rising and falling transitions ($V_M = 0.801\,\text{V}$ for $6\lambda/4\lambda$ inverters).
2. **Channel Length Rule ($L = 0.18\,\mu\text{m} = 2\lambda$):** Channel length is $L = 2\lambda$ on all 278 core transistors to maximize drive current and minimize gate capacitance.
3. **Switching Capacitance:** Devices driving local internal nodes are sized compactly to prevent self-loading; devices driving long post-layout wires (register outputs, P/G outputs, the $C_2$ select line) are sized up (§6).
4. **Magic SCN6M_DEEP Physical Design Rule Optimization:** minimum contactable diffusion width is $4\lambda = 0.36\,\mu\text{m}$; device widths are integer multiples of $\lambda$ ($4\lambda$ … $22\lambda$) so diffusion strips are straight and adjacent devices share source/drain diffusion (Euler-path layout, see `LAYOUT_REPORT.md` §2).

### B. Junction Geometry (`AD / AS / PD / PS`) in the Netlists

The junction capacitance of each source/drain region is computed by the BSIM3v3.2 model from its area and perimeter:
$$C_j = CJ \cdot AD + CJSW \cdot (PD - W) + CJSWG \cdot W$$

| Parameter (TSMC_180nm.txt) | NMOS (`cmosn`) | PMOS (`cmosp`) |
| :--- | :---: | :---: |
| **CJ** (zero-bias area capacitance) | $0.969\,\text{fF}/\mu\text{m}^2$ | $1.172\,\text{fF}/\mu\text{m}^2$ |
| **CJSW** (field sidewall capacitance) | $0.251\,\text{fF}/\mu\text{m}$ | $0.224\,\text{fF}/\mu\text{m}$ |
| **CJSWG** (gate-edge sidewall capacitance)| $0.330\,\text{fF}/\mu\text{m}$ | $0.422\,\text{fF}/\mu\text{m}$ |

Schematic netlists use rule-based estimates (contacted end terminal $4\lambda \times 5\lambda$, shared contacted diffusion $4\lambda \times 6\lambda$, uncontacted stack node $4\lambda \times 4\lambda$; areas and perimeters scale with $W$). Post-layout netlists use the exact drawn geometry extracted by magic.

---

### C. Detailed Sub-Block Descriptions & Subcircuit Netlists

#### 1. Input Sampling Registers (`TSPC_DFF_IN`)
* **Topology:** 11-transistor True Single-Phase Clock positive-edge D-flip-flop.
* **Role:** Samples the 9 primary inputs ($A_0..A_3, B_0..B_3, C_{in}$) on rising clock edge $k$.
* **Netlist File:** [`tspc_dff_in.spice`](netlists/tspc_dff_in.spice)
* **Sizing:** evaluation stacks `MN1`–`MN4` = $0.90\,\mu\text{m}$, `MP3` = $1.44\,\mu\text{m}$, `MN5/MN6` = $0.72\,\mu\text{m}$, output buffer `MP_INV/MN_INV` = $1.62/0.90\,\mu\text{m}$; precharge devices `MP1/MP2` $0.36\,\mu\text{m}$.
```spice
.subckt TSPC_DFF_IN D CLK Q VDD VSS
MP1 X1  CLK VDD VDD CMOSP W=0.36u L=0.18u AD=0.162p AS=0p PD=1.62u PS=0u
MN1 X1  D   V1  VSS CMOSN W=0.9u L=0.18u AD=0.405p AS=0p PD=2.7u PS=0u
MN2 V1  CLK VSS VSS CMOSN W=0.9u L=0.18u AD=0.324p AS=0.972p PD=2.52u PS=4.68u
MP2 X2  CLK VDD VDD CMOSP W=0.36u L=0.18u AD=0.162p AS=0p PD=1.62u PS=0u
MN3 X2  X1  V2  VSS CMOSN W=0.9u L=0.18u AD=0.405p AS=0p PD=2.7u PS=0u
MN4 V2  CLK VSS VSS CMOSN W=0.9u L=0.18u AD=0.324p AS=0p PD=2.52u PS=0u
MP3 Q_B X2  VDD VDD CMOSP W=1.44u L=0.18u AD=0.648p AS=0.7776p PD=3.78u PS=5.04u
MN5 Q_B CLK V3  VSS CMOSN W=0.72u L=0.18u AD=0.324p AS=0.2592p PD=2.34u PS=2.16u
MN6 V3  X2  VSS VSS CMOSN W=0.72u L=0.18u AD=0p AS=0p PD=0u PS=0u
MP_INV Q Q_B VDD VDD CMOSP W=1.62u L=0.18u AD=0.729p AS=0p PD=4.14u PS=0u
MN_INV Q Q_B VSS VSS CMOSN W=0.9u L=0.18u AD=0.405p AS=0p PD=2.7u PS=0u
.ends TSPC_DFF_IN
```

#### 2. Output Boundary Registers (`TSPC_DFF_OUT`)
* **Topology:** 11-transistor TSPC positive-edge D-flip-flop with high-drive output buffer.
* **Role:** Samples the 5 outputs ($S_0..S_3, C_{out}$) on rising clock edge $k+1$ and drives the external test loads.
* **Sizing:** evaluation stacks `MN1`–`MN4` = $0.90\,\mu\text{m}$, `MP3` = $1.08\,\mu\text{m}$, `MN5/MN6` = $0.72\,\mu\text{m}$, output buffer $1.08/0.54\,\mu\text{m}$.
* **Netlist File:** [`tspc_dff_out.spice`](netlists/tspc_dff_out.spice)
```spice
.subckt TSPC_DFF_OUT D CLK Q VDD VSS
MP1 X1  CLK VDD VDD CMOSP W=0.36u L=0.18u AD=0.162p AS=0p PD=1.62u PS=0u
MN1 X1  D   V1  VSS CMOSN W=0.9u L=0.18u AD=0.405p AS=0p PD=2.7u PS=0u
MN2 V1  CLK VSS VSS CMOSN W=0.9u L=0.18u AD=0.324p AS=0.972p PD=2.52u PS=4.68u
MP2 X2  CLK VDD VDD CMOSP W=0.36u L=0.18u AD=0.162p AS=0p PD=1.62u PS=0u
MN3 X2  X1  V2  VSS CMOSN W=0.9u L=0.18u AD=0.405p AS=0p PD=2.7u PS=0u
MN4 V2  CLK VSS VSS CMOSN W=0.9u L=0.18u AD=0.324p AS=0p PD=2.52u PS=0u
MP3 Q_B X2  VDD VDD CMOSP W=1.08u L=0.18u AD=0.486p AS=1.147p PD=3.06u PS=5.22u
MN5 Q_B CLK V3  VSS CMOSN W=0.72u L=0.18u AD=0.324p AS=0.2592p PD=2.34u PS=2.16u
MN6 V3  X2  VSS VSS CMOSN W=0.72u L=0.18u AD=0p AS=0p PD=0u PS=0u
MP_INV Q Q_B VDD VDD CMOSP W=1.08u L=0.18u AD=0.486p AS=0.486p PD=3.06u PS=3.06u
MN_INV Q Q_B VSS VSS CMOSN W=0.54u L=0.18u AD=0.243p AS=0.243p PD=1.98u PS=1.98u
.ends TSPC_DFF_OUT
```

#### 3. Joint 11T Propagate & Generate Cell (`PG_JOINT_11T`)
* **Topology:** 11-transistor cell sharing two input inverters between the propagate ($P = A \oplus B$) transmission gates and the generate ($G = A \cdot B$) pass-transistor logic.
* **Netlist File:** [`pg_block.spice`](netlists/pg_block.spice)
```spice
.subckt PG_JOINT_11T A B P G VDD VSS
MP_INVA A_BAR A VDD VDD CMOSP W=0.54u L=0.18u AD=0.243p AS=0p PD=1.98u PS=0u
MN_INVA A_BAR A VSS VSS CMOSN W=0.54u L=0.18u AD=0.243p AS=0.2916p PD=1.98u PS=2.16u
MP_INVB B_BAR B VDD VDD CMOSP W=0.54u L=0.18u AD=0.2916p AS=0.2916p PD=2.16u PS=2.16u
MN_INVB B_BAR B VSS VSS CMOSN W=0.54u L=0.18u AD=0.2916p AS=0p PD=2.16u PS=0u
MN_TG1 P A_BAR B VSS CMOSN W=0.72u L=0.18u AD=0.3888p AS=0.324p PD=2.52u PS=2.34u
MP_TG1 P A     B VDD CMOSP W=0.72u L=0.18u AD=0p AS=0.324p PD=0u PS=2.34u
MN_TG2 P A     B_BAR VSS CMOSN W=0.72u L=0.18u AD=0p AS=0p PD=0u PS=0u
MP_TG2 P A_BAR B_BAR VDD CMOSP W=0.72u L=0.18u AD=0.3888p AS=0p PD=2.52u PS=0u
MN_G    G A     B VSS CMOSN W=0.9u L=0.18u AD=0.405p AS=0p PD=2.7u PS=0u
MP_G    G A_BAR B VDD CMOSP W=0.9u L=0.18u AD=0.405p AS=0p PD=2.7u PS=0u
MN_PULL G A_BAR VSS VSS CMOSN W=0.72u L=0.18u AD=0p AS=0.324p PD=0u PS=2.34u
.ends PG_JOINT_11T
```

#### 4. Direct Rebalanced AOI321 Carry Generator with Dual Outputs (`CARRY_STAGE_AOI321`)
* **Topology:** 12-transistor static AOI321 complex gate with complementary outputs (`C2`, `C2_B`).
* **Role:** Evaluates $C_2 = G_1 + P_1 G_0 + P_1 P_0 C_{in}$ in a single stage. Pull-down network: $G_1 \parallel [(C_{in} - P_0) \parallel G_0] - P_1$ with $P_1$ at the ground rail and $C_{in}$ at the output.
* **Netlist File:** [`carry_stage.spice`](netlists/carry_stage.spice) (also in `cla_engine.spice`, `cla_4bit.spice`).
```spice
.subckt CARRY_STAGE_AOI321 G1 P1 G0 P0 Cin Cout Cout_B VDD VSS
* pull-down G1 + P1*(G0 + P0*Cin): P1 at the rail, Cin next to the output (late C0 input)
MN_G1  Cout_B G1   VSS  VSS CMOSN W=0.90u L=0.18u AD=0.405p AS=0.486p PD=2.70u PS=2.88u
MN_P1  m_p1   P1   VSS  VSS CMOSN W=0.90u L=0.18u AD=0.405p AS=0.324p PD=2.70u PS=2.34u
MN_G0  Cout_B G0   m_p1 VSS CMOSN W=0.90u L=0.18u AD=0.324p AS=0p PD=2.34u PS=0u
MN_P0  m_c0   P0   m_p1 VSS CMOSN W=0.90u L=0.18u AD=0p AS=0.324p PD=0u PS=2.34u
MN_C0  Cout_B Cin  m_c0 VSS CMOSN W=0.90u L=0.18u AD=0.324p AS=0p PD=2.34u PS=0u
MP_G1  m_top  G1   VDD  VDD CMOSP W=1.98u L=0.18u AD=0.891p AS=1.069p PD=4.86u PS=5.04u
MP_P1  Cout_B P1   m_top VDD CMOSP W=1.98u L=0.18u AD=0.891p AS=0p    PD=4.86u PS=0u
MP_G0  m_mid  G0   m_top VDD CMOSP W=1.98u L=0.18u AD=0.891p AS=0p    PD=4.86u PS=0u
MP_P0  Cout_B P0   m_mid VDD CMOSP W=1.98u L=0.18u AD=0.891p AS=0p    PD=4.86u PS=0u
MP_C0  Cout_B Cin  m_mid VDD CMOSP W=1.98u L=0.18u AD=0p     AS=0p    PD=0u    PS=0u
MP_INV Cout Cout_B VDD VDD CMOSP W=1.08u L=0.18u AD=0.486p AS=0.486p PD=3u  PS=2.88u
MN_INV Cout Cout_B VSS VSS CMOSN W=0.54u L=0.18u AD=0.243p AS=0.2916p PD=1.98u PS=2.16u
.ends CARRY_STAGE_AOI321
```

#### 5. Raw 6T AOI21 Carry Cell (`CARRY_STAGE_6T`) & Inverted-Input XOR (`XOR2_FROM_CB`)
* **Role:** Bit-1 sum $S_1 = P_1 \oplus C_1$ computed from the active-low carry $\overline{C_1}$ without an extra inverter.
```spice
.subckt CARRY_STAGE_6T G P Cin Cout_B VDD VSS
MN_G   Cout_B G   VSS VSS CMOSN W=0.54u L=0.18u AD=0.243p AS=0.243p PD=1.98u PS=1.98u
MN_C   Cout_B Cin m1  VSS CMOSN W=0.54u L=0.18u AD=0.2916p AS=0.1944p PD=2.16u PS=1.8u
MN_P   m1     P   VSS VSS CMOSN W=0.54u L=0.18u AD=0p AS=0.243p PD=0u PS=1.98u
MP_G   m2     G   VDD VDD CMOSP W=0.72u L=0.18u AD=0p AS=0.324p PD=0u PS=2.34u
MP_P   Cout_B P   m2  VDD CMOSP W=0.72u L=0.18u AD=0p AS=0p PD=0u PS=0u
MP_C   Cout_B Cin m2  VDD CMOSP W=0.72u L=0.18u AD=0.3888p AS=0.324p PD=2.52u PS=2.34u
.ends CARRY_STAGE_6T

.subckt XOR2_FROM_CB A B_BAR Y VDD VSS
MP_INVA A_BAR A     VDD VDD CMOSP W=0.36u L=0.18u AD=0.162p AS=0p PD=1.62u PS=0u
MN_INVA A_BAR A     VSS VSS CMOSN W=0.36u L=0.18u AD=0.162p AS=0.1944p PD=1.62u PS=1.8u
MP_INVB B     B_BAR VDD VDD CMOSP W=0.36u L=0.18u AD=0.1944p AS=0.1944p PD=1.8u PS=1.8u
MN_INVB B     B_BAR VSS VSS CMOSN W=0.36u L=0.18u AD=0.1944p AS=0p PD=1.8u PS=0u
MN_TG1 Y A_BAR B VSS CMOSN W=0.36u L=0.18u AD=0.1944p AS=0.162p PD=1.8u PS=1.62u
MP_TG1 Y A     B VDD CMOSP W=0.36u L=0.18u AD=0p AS=0.162p PD=0u PS=1.62u
MN_TG2 Y A     B_BAR VSS CMOSN W=0.36u L=0.18u AD=0p AS=0p PD=0u PS=0u
MP_TG2 Y A_BAR B_BAR VDD CMOSP W=0.36u L=0.18u AD=0.1944p AS=0p PD=1.8u PS=0u
.ends XOR2_FROM_CB
```

#### 6. Standalone 4-Bit Combinational CLA Module (`CLA_4BIT`)
* **Topology:** 124-transistor carry-select core (44T P/G + 6T C1 + 12T C2 + 16T C4 branches + 6T OR2 + 8T S2 + 12T S3 + 16T S0/S1 + 4T MUX C4).
* **Netlist File:** [`cla_4bit.spice`](netlists/cla_4bit.spice)
```spice
.subckt CLA_4BIT a0 a1 a2 a3 b0 b1 b2 b3 Cin S0 S1 S2 S3 Cout VDD VSS
```

#### 7. Complete Integrated 4-Bit CLA Adder Pipeline (`CLA_ADDER_4BIT`)
* **Topology:** 9 input flip-flops, `CLA_4BIT` core, 5 output flip-flops; testbench adds the 5 mandatory 20λ/10λ loads.
* **Netlist File:** [`cla_adder_4bit_complete.spice`](netlists/cla_adder_4bit_complete.spice)
* **Transistor Total:** 278 core transistors ($W_{tot} = 212.94\,\mu\text{m}$) + 10 load transistors ($13.50\,\mu\text{m}$) = 288.

---

### D. Sub-Block Transistor Sizing Specification Summary

| Sub-Block | Transistor Role | Device Type | Width ($W$) | Length ($L$) | $W / \lambda$ | Layout / Design Rationale |
| :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| **TSPC_DFF_IN** (9x) | MP1, MP2 | PMOS | $0.36\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $4\lambda$ | Minimum precharge devices |
| | MN1..MN4 | NMOS | $0.90\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $10\lambda$ | Fast evaluation of X1/X2: short clock-to-Q and hold time |
| | MN5, MN6 (Q_B pulldown) | NMOS | $0.72\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $8\lambda$ | Drives the larger output buffer |
| | MP3 (Eval Pull-Up) | PMOS | $1.44\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $16\lambda$ | Fast pull-up of $Q_B$ (2 × 0.72 µm fingers) |
| | MP_INV / MN_INV | P / N | $1.62 / 0.90\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $18\lambda / 10\lambda$ | Drives the routed register-output wires and, through the P/G pass gates, the P nets |
| **TSPC_DFF_OUT** (5x)| MP1, MP2 | PMOS | $0.36\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $4\lambda$ | Minimum precharge devices |
| | MN1..MN4 | NMOS | $0.90\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $10\lambda$ | Short hold time |
| | MN5, MN6 | NMOS | $0.72\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $8\lambda$ | Q_B pull-down |
| | MP3 (Eval Pull-Up) | PMOS | $1.08\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $12\lambda$ | Fast pull-up of $Q_B$ |
| | MP_INV / MN_INV | P / N | $1.08 / 0.54\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $12\lambda / 6\lambda$ | Drives the mandatory $20\lambda/10\lambda$ load |
| **PG_JOINT_11T** (4x)| MP_INVA/B, MN_INVA/B | P / N | $0.54\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $6\lambda$ | Shared input inverters (drive TG gates) |
| | MN_TG1/2, MP_TG1/2 | P / N | $0.72\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $8\lambda$ | Low-resistance propagate path into the AOI321 |
| | MN_G, MP_G / MN_PULL | P / N | $0.90 / 0.72\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $10\lambda / 8\lambda$ | Generate pass gate / pull-down |
| **CARRY_STAGE_6T** (1x)| MN_G, MN_C, MN_P | NMOS | $0.54\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $6\lambda$ | Pulldown of $\overline{C_1}$ |
| | MP_G, MP_P, MP_C | PMOS | $0.72\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $8\lambda$ | Balanced pull-up |
| **CARRY_STAGE (AOI21)** (2x)| MN_G, MN_C, MN_P | NMOS | $0.54\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $6\lambda$ | Pulldown for $C_{4,0}, C_{4,1}$ |
| | MP_G, MP_P, MP_C | PMOS | $0.72\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $8\lambda$ | Balanced pull-up |
| | MP_INV / MN_INV | P / N | $0.90 / 0.54\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $10\lambda / 6\lambda$ | Restores active-high carry |
| **CARRY_STAGE_AOI321** (1x)| MN_G1..MN_C0 (5x) | NMOS | $0.90\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $10\lambda$ | Low on-resistance through the 3-series stack |
| | MP_G1..MP_C0 (5x) | PMOS | $1.98\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $22\lambda$ | 3-series PMOS network (laid out as 2 × 0.99 µm fingers) |
| | MP_INV / MN_INV | P / N | $1.08 / 0.54\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $12\lambda / 6\lambda$ | Produces $C_2$; kept small to unload the $\overline{C_2}$ node |
| **MUX21_TG** (3x) | MP0, MP1, MN0, MN1 | P / N | $0.54\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $6\lambda$ | Low on-resistance selection |
| **XOR2_OPT** (2x: $S_0$, $S_3$) | MP_TG1/2, MP_INVA | PMOS | $0.72\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $8\lambda$ | Output pass gates drive the 20λ/10λ load |
| | MN_TG1/2 | NMOS | $0.54\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $6\lambda$ | Output pass gates |
| | MN_INVA, MP_INVB, MN_INVB | N / P | $0.36\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $4\lambda$ | Low input capacitance |
| **XOR2_FROM_CB** (1x: $S_1$) | all 8 devices | P / N | $0.36\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $4\lambda$ | Low input capacitance |
| **INV** (2x: $S_{2,1}$, $S_{2,0}$) | MP / MN | P / N | $0.54 / 0.36\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $6\lambda / 4\lambda$ | Restored data inputs of the $S_2$ multiplexer |
| **OR2** (1x) | MN1, MN2, MP1, MP2 | N / P | $0.36\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $4\lambda$ | Low-load NOR stage |
| | MP3 / MN3 | P / N | $0.90 / 0.54\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $10\lambda / 6\lambda$ | Drives $C_{3,1}$ |
| **Output Loads** (5x)| MP_LOAD / MN_LOAD | P / N | $1.80 / 0.90\,\mu\text{m}$ | $0.18\,\mu\text{m}$ | $20\lambda / 10\lambda$| Mandated external test inverter loads |

---

### E. Transistor-Level Schematics (final sizing)

Drawn from the final netlists in [`netlists`](netlists): every device with its W/L (µm), gate net and the stage it belongs to; each drawing was checked device by device against the netlist connectivity. The same pages are collected in [`cla_adder_transistor_schematics.pdf`](cla_adder_transistor_schematics.pdf).

![CLA_ADDER_4BIT block diagram](layout/images/schematics/blk_CLA_ADDER_4BIT.png)

![CLA_4BIT block diagram](layout/images/schematics/blk_CLA_4BIT.png)

![TSPC_DFF_IN schematic](layout/images/schematics/sch_TSPC_DFF_IN.png)

![TSPC_DFF_OUT schematic](layout/images/schematics/sch_TSPC_DFF_OUT.png)

![PG_JOINT_11T schematic](layout/images/schematics/sch_PG_JOINT_11T.png)

![CARRY_STAGE_6T schematic](layout/images/schematics/sch_CARRY_STAGE_6T.png)

![CARRY_STAGE_AOI321 schematic](layout/images/schematics/sch_CARRY_STAGE_AOI321.png)

![CARRY_STAGE schematic](layout/images/schematics/sch_CARRY_STAGE.png)

![OR2 schematic](layout/images/schematics/sch_OR2.png)

![MUX21_TG schematic](layout/images/schematics/sch_MUX21_TG.png)

![XOR2_OPT schematic](layout/images/schematics/sch_XOR2_OPT.png)

![XOR2_FROM_CB schematic](layout/images/schematics/sch_XOR2_FROM_CB.png)

![INV schematic](layout/images/schematics/sch_INV.png)

![AND2 schematic](layout/images/schematics/sch_AND2.png)

---

## 2. Electrical, Timing & Performance Metrics ($V_{DD} = 1.80\,\text{V}$)

All values are NGSPICE results (data in `layout/sim/final_metrics.json`). *Schematic* = the netlists above; *post-layout* = the magic-extracted netlist of the final layout.

### A. Flip-Flop Sequential Timing Characterization (Item 4)

Setup (hold) time = the smallest D-before-CLK (D-after-CLK) interval at which the flip-flop still captures correctly with a clock-to-Q no more than 10 % above nominal; 50 % points, 50 ps edges; load 3 fF (`TSPC_DFF_IN`) or the 20λ/10λ inverter (`TSPC_DFF_OUT`); worst of rising/falling data.

| Timing Parameter | TSPC_DFF_IN schematic | TSPC_DFF_IN post-layout | TSPC_DFF_OUT schematic | TSPC_DFF_OUT post-layout |
| :--- | :---: | :---: | :---: | :---: |
| **Setup time** | -5.1 ps | -3.3 ps | -5.7 ps | -2.7 ps |
| **Hold time** | 37.2 ps | 42.8 ps | 33.9 ps | 38.5 ps |
| **Clock-to-Q, Q rising** | 93.0 ps | 122.8 ps | 93.1 ps | 119.1 ps |
| **Clock-to-Q, Q falling** | 121.2 ps | 145.5 ps | 132.0 ps | 165.0 ps |
| **Transistor count** | 11 | 11 | 11 | 11 |

Negative setup times are normal for TSPC registers; the $f_{max}$ formula clamps them to 0. Hold safety: the fastest register-to-register path (input clock-to-Q + $C_0 \to S_0$, 178.3 ps post-layout) is far longer than the hold time.

---

### B. Worst-Case Combinational Critical Path Delay ($t_{pd,max}$, Item 9)
* **Input condition:** $A = 1111_2$, $B = 0000_2$ ($P_i = 1, G_i = 0$ for all bits).
* **Transition:** $C_0$ toggling $0 \to 1$ and $1 \to 0$ (ideal source, $t_r = t_f = 50\,\text{ps}$), every output loaded by the 20λ/10λ inverter, 50 %–50 % delays, both $t_{pLH}$ and $t_{pHL}$.

| Output | $C_0 \uparrow$ schematic | $C_0 \uparrow$ post-layout | $C_0 \downarrow$ schematic | $C_0 \downarrow$ post-layout |
| :---: | :---: | :---: | :---: | :---: |
| **$S_0$** | 47.4 ps | 55.5 ps | 75.4 ps | 104.0 ps |
| **$S_1$** | 98.3 ps | 160.1 ps | 197.1 ps | 297.7 ps |
| **$S_2$** | 208.6 ps | 345.3 ps | 308.2 ps | 455.5 ps |
| **$S_3$** | 290.5 ps | 446.4 ps | 304.0 ps | 440.1 ps |
| **$C_4$ ($C_{out}$)** | 220.5 ps | 342.8 ps | 218.3 ps | 301.3 ps |
| **$t_{pd,max}$** | | | **308.2 ps** | **455.5 ps** |

The worst-case output is a sum bit ($S_2$/$S_3$, which wait for the $C_2$-selected multiplexers), so $t_{pd,max} = 308.2\,\text{ps}$ schematic and $455.5\,\text{ps}$ post-layout. (The first version of this report took $C_4$ = 252.9 ps as $t_{pd,max}$; with the original sizing the slowest output was actually $S_2$ at 409.4 ps.)

---

### C. Maximum Operating Frequency ($f_{max}$, Items 6 and 10)

#### 1. Item-10 formula
$$f_{max} = \frac{1}{t_{pd,max} + t_{setup} + t_{hold}}$$
* Schematic: $1/(308.2 + 0 + 37.2)\,\text{ps} = \mathbf{2.896\,GHz}$
* Post-layout: $1/(455.5 + 0 + 42.8)\,\text{ps} = \mathbf{2.007\,GHz}$

#### 2. Register-to-register bound (adds input clock-to-Q)
$$T_{clk,min} \geq t_{c-q,max} + t_{pd,max} + t_{setup}$$
* Schematic: $121.2 + 308.2 + 0 = 429.4\,\text{ps}$ → 2.329 GHz
* Post-layout: $145.5 + 455.5 + 0 = 600.9\,\text{ps}$ → 1.664 GHz

#### 3. Exhaustive verification (the reliable maximum)
The complete pipelined adder was simulated with all 512 input vectors at decreasing clock periods; a vector passes only if all five registered outputs are correct, valid logic levels at the next output-register clock edge (Fig. 1(iii)):

| Clock | Schematic: errors / 512 | Post-layout: errors / 512 |
| :---: | :---: | :---: |
| 1.000 GHz (1000 ps) | **0 (pass)** | **0 (pass)** |
| 1.111 GHz (900 ps) | — | **0 (pass)** |
| 1.250 GHz (800 ps) | — | **0 (pass)** |
| 1.282 GHz (780 ps) | — | **0 (pass)** |
| 1.299 GHz (770 ps) | — | **0 (pass)** |
| 1.316 GHz (760 ps) | — | **0 (pass)** |
| 1.333 GHz (750 ps) | — | **0 (pass)** |
| 1.351 GHz (740 ps) | — | 1 |
| 1.389 GHz (720 ps) | — | 18 |
| 1.429 GHz (700 ps) | **0 (pass)** | — |
| 1.667 GHz (600 ps) | **0 (pass)** | — |
| 1.786 GHz (560 ps) | **0 (pass)** | — |
| 1.923 GHz (520 ps) | **0 (pass)** | — |
| 2.083 GHz (480 ps) | 2 | — |

**Highest error-free clock (counting order): 1.923 GHz schematic, 1.333 GHz post-layout.** The formula and the register bound only cover the $C_0$-toggle path; the slowest real transitions switch operand $B$ ($1111 \to 0000$) so that all $P_i/G_i$ and then $C_2$ change. These set the verified limit. At the formula frequency the circuit fails (173/512 vectors post-layout).

---

### D. Power & Energy Metrics (Item 11)

$P_{avg} = \frac{V_{DD}}{T}\int I_{VDD}\,dt$ averaged over all 512 vectors (realistic switching activity), 20λ/10λ loads on every output.

| Parameter | Schematic @ 1.923 GHz | **Post-layout @ 1.333 GHz** | Schematic @ 1.0 GHz | Post-layout @ 1.0 GHz |
| :--- | :---: | :---: | :---: | :---: |
| **Average power $P_{avg}$** | 1.395 mW | **1.420 mW** | 0.752 mW | 1.084 mW |
| **PDP $= P_{avg} \times t_{pd,max}$** | 429.9 fJ | **646.6 fJ** | | |
| **EDP $= P_{avg} \times t_{pd,max}^2$** | 1.325e-22 J·s | **2.945e-22 J·s** | | |
| **Functional status** | 512/512 | 512/512 | 512/512 | 512/512 |

At the Item-10 formula frequency: post-layout 2.123 mW (PDP 966.7 fJ) and schematic 2.056 mW (PDP 633.4 fJ), with the functional failures noted above.

---

### E. Exhaustive 512-Vector Brute-Force Functional Validation

- **Input space:** $A \in [0..15]$, $B \in [0..15]$, $C_{in} \in \{0,1\}$ → **512 vectors**, applied in binary counting order of the 9-bit word $\{A, B, C_{in}\}$, so $C_{in}$ toggles on every vector.
- **Pipelined alignment:** vector $i$ changes 0.4 T before clock edge $i$, is captured at edge $i$, computed by the core, captured by the output registers at edge $i+1$ and checked just before edge $i+2$.
- **Criteria:** every sum bit and $C_{out}$ equals $A + B + C_{in}$ and is a valid logic level ($< 0.2V_{DD}$ or $> 0.8V_{DD}$).
- **Result:** **512 / 512 vectors pass** up to 1.923 GHz (schematic) and 1.333 GHz (post-layout).

---

## 3. Noise Margin Characterization & VTC Analysis

| Parameter | $4\lambda / 4\lambda$ Inverter | $6\lambda / 4\lambda$ Inverter |
| :--- | :---: | :---: |
| **Output Low ($V_{OL}$)** | $0.000\,\text{V}$ | $0.000\,\text{V}$ |
| **Output High ($V_{OH}$)** | $1.800\,\text{V}$ | $1.800\,\text{V}$ |
| **Input Low ($V_{IL}$)** | $0.590\,\text{V}$ | $0.634\,\text{V}$ |
| **Input High ($V_{IH}$)** | $0.848\,\text{V}$ | $0.897\,\text{V}$ |
| **Switching Point ($V_M$)** | $0.762\,\text{V}$ | $0.801\,\text{V}$ |
| **Noise Margin Low ($NM_L$)** | **$0.590\,\text{V}$ (32.8 % of $V_{DD}$)** | **$0.634\,\text{V}$ (35.2 % of $V_{DD}$)** |
| **Noise Margin High ($NM_H$)**| **$0.952\,\text{V}$ (52.9 % of $V_{DD}$)** | **$0.903\,\text{V}$ (50.2 % of $V_{DD}$)** |

($V_{IL}, V_{IH}$ at the unity-gain points of the DC transfer curve; re-measured for this revision.)

---

## 4. Transistor Counts & Gate-Width Breakdown

| Circuit Sub-Block | NMOS | PMOS | Total Tr | NMOS Width | PMOS Width | Total Width | Channel Area ($W \times L$) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **A: Input registers (9x TSPC_DFF_IN)** | 63 | 36 | 99 | 53.46 µm | 34.02 µm | 87.48 µm | 15.746 µm² |
| **B: P/G logic (4x PG_JOINT_11T)** | 24 | 20 | 44 | 16.56 µm | 13.68 µm | 30.24 µm | 5.443 µm² |
| **C: AOI21 carry cells (C1 6T + 2x 8T)** | 11 | 11 | 22 | 5.94 µm | 8.28 µm | 14.22 µm | 2.560 µm² |
| **D: AOI321 carry cell (C2)** | 6 | 6 | 12 | 5.04 µm | 10.98 µm | 16.02 µm | 2.884 µm² |
| **E: Sum XOR logic (S0, S1, S3)** | 12 | 12 | 24 | 5.04 µm | 6.48 µm | 11.52 µm | 2.074 µm² |
| **F: MUX & speculative logic (3 MUX + OR2 + 2 INV)** | 11 | 11 | 22 | 5.22 µm | 5.94 µm | 11.16 µm | 2.009 µm² |
| **G: Output registers (5x TSPC_DFF_OUT)** | 35 | 20 | 55 | 27.90 µm | 14.40 µm | 42.30 µm | 7.614 µm² |
| **Total Core Adder (278 tr)** | **162** | **116** | **278** | **119.16 µm** | **93.78 µm** | **212.94 µm** | **38.329 µm²** |
| Standalone combinational core (`CLA_4BIT`) | 64 | 60 | 124 | | | 83.16 µm | |
| Output test loads (5x 20λ/10λ) | 5 | 5 | 10 | 4.50 µm | 9.00 µm | 13.50 µm | 2.430 µm² |

Layout: 43.38 µm × 35.73 µm = **1550 µm²** for the complete pipelined adder (14 registers + core), DRC-clean and LVS-matched (`LAYOUT_REPORT.md`).

### Architectural Comparison across Revisions

The baseline ripple and parallel-prefix columns are the values reported for those earlier designs (not re-simulated).

| Metric | Baseline Serial Ripple CLA | Parallel Prefix (Kogge-Stone) | **Hierarchical Carry-Select (this work)** |
| :--- | :---: | :---: | :---: |
| **Combinational core FETs** | 120 tr | 176 tr | **124 tr** |
| **Total core FETs** | 274 tr | 330 tr | **278 tr** |
| **Core active width ($W_{tot}$)** | $98.91\,\mu\text{m}$ | $140.49\,\mu\text{m}$ | **212.94 µm** |
| **Critical delay ($t_{pd,max}$, schematic)** | $723.8\,\text{ps}$ | $611.8\,\text{ps}$ | **308.2 ps** (-57.4 % vs baseline, -49.6 % vs prefix) |
| **Formula $f_{max}$ (schematic)** | $1.319\,\text{GHz}$ | $1.524\,\text{GHz}$ | **2.896 GHz** |
| **Verified $f_{max}$ (schematic)** | $1.220\,\text{GHz}$ | $1.500\,\text{GHz}$ | **1.923 GHz** |
| **Verified $f_{max}$ (post-layout)** | — | — | **1.333 GHz** |

### Why this architecture was chosen (alternatives considered)

The final design was reached by building and measuring the competing options, not by choosing one up front. Each row below was simulated (most were also laid out and extracted) and lost on the numbers shown.

| Alternative considered | Result | Why the final design was kept |
| :--- | :--- | :--- |
| Serial ripple CLA ($C_{i+1} = G_i + P_i C_i$, one AOI21 per bit) | 723.8 ps schematic $t_{pd,max}$ | Every carry waits for the previous one. The 2+2 carry-select is 57 % faster for 4 extra transistors. |
| Kogge-Stone parallel prefix | 611.8 ps, 176 core transistors | For 4 bits the prefix tree adds levels and wiring but no speed. The final design is 49.6 % faster with 52 fewer transistors. |
| Full single-level look-ahead (every carry in one gate) | not built | $C_4$ would need 5 series devices in both networks. Keeping drive means about 5x wider stacks, and $C_{in}$/$P_0$ would each drive 5 gates. Rejected on analysis. |
| $C_2$ from $C_1$ through two TG multiplexers (variant TG1, laid out) | post-layout worst transition 1192 ps vs 1012 ps (+18 %); $C_{in}\to S_3$ fall 694 vs 510 ps | One more series stage on the carry path. The single AOI321 stage for $C_2$ is faster on both edges. |
| Wait for $C_2$, then compute the upper half (no speculation) | upper outputs start only after $C_2$ | Speculating both cases means $S_2$, $S_3$ and $C_4$ are ready one multiplexer delay after $C_2$ settles. |
| Hybrid-latch flip-flop (HLFF) registers instead of TSPC (laid out) | post-layout 1.389 GHz in counting order, but about 3.4 mW and only about 50 ps of hold margin on the shortest register path | The final TSPC version reaches 1.333 GHz at 1.42 mW (less than half the power). It also has a 42.8 ps hold time with no race risk, and is a true single-phase clock. |
| Pseudo-NMOS AOI for $C_2$ | faster pre-layout, but static current in every cycle | Static power, plus a degraded (ratioed) output low level. Dropped before layout. |
| Dual-rail two-clock domino CLA (separate experiment) | 2.5 GHz post-layout, but about 23 mW, 8188 µm², 546 transistors, two external clocks | Needs two clocks and has no keepers. It also costs 16x the power and 5x the area of the final design. Kept outside the submitted design. |

The remaining choices (sizing, layout style and placement) are documented step by step in §6 below and in `LAYOUT_REPORT.md` §8. In short: pre-layout, upsizing never helped. Post-layout, only the drivers of long wires were widened, and the $C_2$ inverter was made *smaller* because its gate loads the slowest node.

---

## 5. Complete Netlist Catalog (10 Standalone Netlists)

Every component has its own standalone SPICE netlist in [`netlists`](netlists), annotated with SCN6M_DEEP junction parasitics:
1. [`and2.spice`](netlists/and2.spice): 6-transistor static CMOS AND2 gate.
2. [`xor2_opt.spice`](netlists/xor2_opt.spice): 8-transistor transmission-gate XOR.
3. [`carry_stage.spice`](netlists/carry_stage.spice): 6T raw AOI21, 8T AOI21 and 12T rebalanced AOI321 carry cells.
4. [`tspc_dff_in.spice`](netlists/tspc_dff_in.spice): 11-transistor TSPC input register.
5. [`tspc_dff_out.spice`](netlists/tspc_dff_out.spice): 11-transistor TSPC output register (high-drive buffer).
6. [`pg_block.spice`](netlists/pg_block.spice): 4-bit joint propagate & generate block (4x `PG_JOINT_11T`, 44 transistors).
7. [`cla_engine.spice`](netlists/cla_engine.spice): speculative carry-look-ahead engine (direct AOI321 $C_2$, 6T $C_1$).
8. [`sum_block.spice`](netlists/sum_block.spice): speculative sum block (pre-multiplexed $C_3$, direct $\overline{C_1}$).
9. [`cla_4bit.spice`](netlists/cla_4bit.spice): standalone 4-bit combinational CLA (124 transistors, explicit $C_{in}$ port).
10. [`cla_adder_4bit_complete.spice`](netlists/cla_adder_4bit_complete.spice): complete pipelined adder (278 core transistors + 10 test-load transistors).

Each netlist has a matching magic layout in [`layout/mag_v3`](layout/mag_v3) and an extracted post-layout netlist (`<CELL>_pex.spice`).

---

## 6. Design Revision Notes (sizing changes for post-layout speed)

### Revision 1 (first post-layout sizing)

Compared with the first version of this design (original netlists kept in `layout/sim/variants/ORIG/`), three sub-blocks were resized after post-layout analysis; topology unchanged:

| Device(s) | Original | Revision 1 | Reason |
| :--- | :---: | :---: | :---: |
| `TSPC_DFF_IN` MP_INV / MN_INV | 0.54 / 0.36 µm | 1.08 / 0.54 µm | drive the routed register-output wires |
| `TSPC_DFF_IN` MN5 / MN6 | 0.36 µm | 0.54 µm | drive the larger buffer |
| `PG_JOINT_11T` transmission gates | 0.36 µm | 0.72 µm | lower resistance into the AOI321 inputs |
| `PG_JOINT_11T` MN_G / MP_G / MN_PULL | 0.54 µm | 0.90 / 0.90 / 0.72 µm | faster generate signals |
| `PG_JOINT_11T` input inverters | 0.36 µm | 0.54 µm | drive the wider TG gates |
| `CARRY_STAGE_AOI321` MP_INV / MN_INV | 1.08 / 0.54 µm | 1.62 / 0.81 µm | drive the $C_2$ select line |

### Revision 2 (this version: registers, $C_2$ stage, $S_2$ buffer)

A second post-layout pass (every candidate laid out, DRC/LVS-checked, extracted and simulated; `LAYOUT_REPORT.md` §8.3) made the following changes. They are sizing changes, one re-ordering of series transistors and one added inverter; the architecture is unchanged and all registers stay on the single clock wire.

| Device(s) | Revision 1 | **Final** | Reason |
| :--- | :---: | :---: | :--- |
| `TSPC_DFF_IN` MN1–MN4 | 0.36 µm | 0.90 µm | faster X1/X2 evaluation: clock-to-Q (Q falling) and hold time |
| `TSPC_DFF_IN` MP3 | 0.72 µm | 1.44 µm | faster $Q_B$ pull-up |
| `TSPC_DFF_IN` MN5 / MN6 | 0.54 µm | 0.72 µm | keeps the Q-rising path balanced |
| `TSPC_DFF_IN` MP_INV / MN_INV | 1.08 / 0.54 µm | 1.62 / 0.90 µm | the register output drives the P nets through the P/G pass gates |
| `TSPC_DFF_OUT` MN1–MN4 / MP3 / MN5, MN6 | 0.36 / 0.45 / 0.36 µm | 0.90 / 1.08 / 0.72 µm | hold time 58.2 → 42.8 ps (Item-10 formula) |
| `CARRY_STAGE_AOI321` NMOS network | $C_{in}$ at the ground rail | $C_{in}$ at the output, $P_1$ at the rail | internal nodes are already discharged when the late $C_0$ arrives |
| `CARRY_STAGE_AOI321` MP_INV / MN_INV | 1.62 / 0.81 µm | 1.08 / 0.54 µm | the $\overline{C_2}$ node (AOI output, 3 multiplexers, wiring) is the slowest node of the adder; a smaller inverter unloads it |
| `XINV_S2` (new `INV`) | — | 0.54 / 0.36 µm | $S_2$ multiplexer input $S_{2,0}$ is a restored copy of $P_2$ |
| `XOR2_OPT` MP_TG / MN_TG / MP_INVA | 0.36 µm | 0.72 / 0.54 / 0.72 µm | $S_0$/$S_3$ output pass gates drive the 20λ/10λ load |

| Effect (post-layout) | Revision 1 layout | **Final layout** |
| :--- | :---: | :---: |
| $t_{pd,max}$ (Item 9) | 517.6 ps | **455.5 ps** |
| Formula $f_{max}$ (Item 10) | 1.737 GHz | **2.007 GHz** |
| Highest error-free clock, 512 vectors in counting order | 1.149 GHz | **1.333 GHz** |
| `TSPC_DFF_IN` clock-to-Q (worst) / hold | 188.8 / 58.2 ps | 145.5 / 42.8 ps |
| Transistors | 276 | 278 |
| Layout area | 1414 µm² | 1550 µm² |

| Effect (schematic) | Original sizing | Revision 1 | Final |
| :--- | :---: | :---: | :---: |
| $t_{pd,max}$ | 409.4 ps | 379.6 ps | 308.2 ps |
| Verified $f_{max}$ (counting order) | 1.818 GHz | 1.667 GHz | 1.923 GHz |

The larger gates pay off once the real wiring capacitance is present, which is what determines the speed of the fabricated circuit; the price is layout area and switching power.
