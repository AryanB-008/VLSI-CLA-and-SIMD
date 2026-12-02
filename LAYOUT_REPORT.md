# 4-Bit CLA Adder: Physical Layout, Post-Layout Extraction & Verification Report

*Technology: TSMC 0.18 um models (`TSMC_180nm.txt`), MOSIS SCN6M_DEEP lambda rules (`SCN6M_DEEP.09.tech27`, lambda = 0.09 um), magic 8.3, ngspice 45.*

## 1. Final results (course project Part-I, items 4 and 6-11)

Final design = the netlists in `netlists/` (sizing of sections 8.2 and 8.3) and the layout in `layout/mag_v3/`.  *Schematic* = pre-layout netlist, *post-layout* = magic-extracted netlist (devices with drawn AD/AS/PD/PS + all parasitic capacitances).  The original netlists (before any sizing change) are given for reference; they are reconstructed exactly in `layout/sim/variants/ORIG/`.  All numbers below are NGSPICE results (data: `layout/sim/final_metrics.json`).  The 512-vector results are for the vectors applied in counting {A, B, Cin} order (section 7).

### 1.1 Summary

| Metric | Original netlist (schematic) | Final netlist (schematic) | **Final layout (post-layout)** |
| :--- | :---: | :---: | :---: |
| Worst-case delay t_pd,max (Item 9) | 409.4 ps, S2 (C0_fall) | 308.2 ps, S2 (C0_fall) | **455.5 ps, S2 (C0_fall)** |
| f_max = 1/(t_pd,max + t_setup + t_hold) (Item 10) | 2.240 GHz | 2.896 GHz | **2.007 GHz** |
| Highest clock with 512/512 vectors correct, counting order (Items 6, 10) | 1.818 GHz | 1.923 GHz | **1.333 GHz** |
| First failing clock tested | 2.000 GHz (2 err) | 2.083 GHz (2 err) | 1.351 GHz (1 err) |
| P_avg at the verified clock (Item 11) | 0.823 mW | 1.395 mW | **1.420 mW** |
| PDP = P_avg x t_pd,max | 336.8 fJ | 429.9 fJ | **646.6 fJ** |
| EDP = P_avg x t_pd,max^2 | 1.379e-22 J s | 1.325e-22 J s | **2.945e-22 J s** |
| P_avg at 1.0 GHz | 0.462 mW | 0.752 mW | 1.084 mW |
| Transistors | 276 | 278 | 278 (LVS-matched) |
| Total gate width (core / all) | 67.14 / 132.39 um | 83.16 / 212.94 um | same as schematic |
| Layout | - | - | 43.38 x 35.73 um = 1550 um^2, DRC 0, LVS match |

*Item 10 note.*  The prescribed formula adds the flip-flop setup and hold times to the Item-9 delay but leaves out the clock-to-Q delay of the input register and the slower operand-transition paths (B 1111 -> 0000), so it is an upper bound.  At the formula frequency the circuit does **not** operate correctly (173/512 failing vectors post-layout, 165/512 schematic).  The frequency to quote as the reliable maximum is the brute-force verified one.  For completeness, power at the formula f_max: post-layout 2.123 mW (PDP 966.7 fJ), schematic 2.056 mW (PDP 633.4 fJ).

### 1.2 Item 4 - TSPC D flip-flops: setup, hold, clock-to-Q

Setup (hold) time = smallest D-before-CLK (D-after-CLK) interval at which the flip-flop still captures correctly with a clock-to-Q no more than 10 % above nominal (50 % points, 50 ps edges; load: 3 fF for TSPC_DFF_IN, the 20L/10L inverter for TSPC_DFF_OUT).  Worst of rising/falling data.

| Flip-flop | Metric | Original (schematic) | Final (schematic) | Final (post-layout) |
| :--- | :--- | :---: | :---: | :---: |
| `TSPC_DFF_IN` | clock-to-Q, Q rising | 94.1 ps | 93.0 ps | 122.8 ps |
| `TSPC_DFF_IN` | clock-to-Q, Q falling | 121.5 ps | 121.2 ps | 145.5 ps |
| `TSPC_DFF_IN` | setup time | -7.8 ps | -5.1 ps | -3.3 ps |
| `TSPC_DFF_IN` | hold time | 37.0 ps | 37.2 ps | 42.8 ps |
| `TSPC_DFF_OUT` | clock-to-Q, Q rising | 105.3 ps | 93.1 ps | 119.1 ps |
| `TSPC_DFF_OUT` | clock-to-Q, Q falling | 156.3 ps | 132.0 ps | 165.0 ps |
| `TSPC_DFF_OUT` | setup time | -5.9 ps | -5.7 ps | -2.7 ps |
| `TSPC_DFF_OUT` | hold time | 34.4 ps | 33.9 ps | 38.5 ps |

Negative setup times are normal for TSPC registers; the f_max formula clamps them to 0.  Hold check: the fastest register-to-register path (input clk-to-Q + C0 -> S0) is 178.3 ps post-layout, well above the 42.8 ps hold time, so there is no hold violation.

### 1.3 Item 9 - critical-path delay (A = 1111, B = 0000, C0 toggling)

50 %-50 % from the C0 edge (ideal 50 ps source driving the CLA core input) to each output, every output loaded by the mandatory Wp/Wn = 20L/10L inverter; post-layout uses the extracted `CLA_4BIT` block.

| Output | C0 rise: schematic | C0 rise: post-layout | C0 fall: schematic | C0 fall: post-layout |
| :--- | :---: | :---: | :---: | :---: |
| S0 | 47.4 ps | 55.5 ps | 75.4 ps | 104.0 ps |
| S1 | 98.3 ps | 160.1 ps | 197.1 ps | 297.7 ps |
| S2 | 208.6 ps | 345.3 ps | 308.2 ps | 455.5 ps |
| S3 | 290.5 ps | 446.4 ps | 304.0 ps | 440.1 ps |
| Cout | 220.5 ps | 342.8 ps | 218.3 ps | 301.3 ps |
| **t_pd,max** | | | **308.2 ps** | **455.5 ps** |

C0 rising makes S fall 1111 -> 0000 and C4 rise; C0 falling the reverse.  The slowest output is a sum bit (S2 (C0_fall) post-layout; S2/S3 wait for the C2-selected multiplexers), not C4.

### 1.4 Item 8 - schematic vs post-layout comparison (final design)

| Quantity | Schematic | Post-layout | Change |
| :--- | :---: | :---: | :---: |
| t_pd,max (Item 9) | 308.2 ps | 455.5 ps | +47.8 % |
| C0 -> C4 (rise / fall worst) | 220.5 ps | 342.8 ps | +55.5 % |
| TSPC_DFF_IN clock-to-Q (worst) | 121.2 ps | 145.5 ps | +20.0 % |
| TSPC_DFF_OUT clock-to-Q (worst) | 132.0 ps | 165.0 ps | +25.1 % |
| Hold time (worst register) | 37.2 ps | 42.8 ps | +15.1 % |
| f_max formula (Item 10) | 2.896 GHz | 2.007 GHz | -30.7 % |
| Verified max clock (512/512) | 1.923 GHz | 1.333 GHz | -30.7 % |
| P_avg at 1.0 GHz | 0.752 mW | 1.084 mW | +44.1 % |
| PDP at verified clock | 429.9 fJ | 646.6 fJ | +50.4 % |

Post-layout, t_pd,max grows 48 % from interconnect, contact and junction parasitics; power at a fixed 1 GHz grows 44 % (switched wiring capacitance).

### 1.5 Item 7 - floor plan and pitches

* Floor plan: 5 standard-cell rows (alternate rows mirrored, shared VDD/VSS rails); the 9 input registers, 5 output registers and the 17 CLA-core cells are placed by the annealer with the carry cone (bit-0/1 registers, PG0/PG1, AOI321, C2 multiplexers) clustered; see section 4.
* **Horizontal pitches**: block routing grid 9 lambda (0.81 um, metal4/metal5); contacted gate pitch 9 lambda (0.81 um); uncontacted (stacked-node) gate pitch 7 lambda (0.63 um).
* **Vertical pitches**: in-cell routing track pitch 9 lambda (0.81 um, metal1 and metal3 tracks at the same y); cell height 62 + 9T lambda (T = tracks); row pitch = row height - 8 lambda (shared rail); top-cell row heights [82, 87, 93, 85, 82] lambda.


### 1.6 Item 7 - floor plan figure and measured pitches

The floor plan below is drawn from the placement stored in the final layout (`layout/mag_v3/CLA_ADDER_4BIT.mag`): every cell at its real position and size, grouped by function, with the five rows, the shared supply rails (rows are alternately mirrored so that neighbouring rows share one VDD or VSS rail) and the supply straps. The second figure measures the pitches of the standard-cell template on a leaf cell: poly gates on a 9 λ grid (horizontal pitch) and metal1 routing tracks on a 9 λ grid (vertical pitch).

![floor plan](layout/images/plots/q1_7_floorplan.png)

![pitches](layout/images/plots/q1_7_pitches.png)

| Pitch | Direction | Value |
| :--- | :---: | :---: |
| Contacted gate pitch (poly centre to centre) | horizontal | 9 λ = 0.81 µm |
| Block routing grid (metal4 / metal5 tracks, pin positions) | horizontal / vertical | 9 λ = 0.81 µm |
| In-cell routing tracks (metal1, metal3 stacked on the same y) | vertical | 9 λ = 0.81 µm |
| Cell height | vertical | 62 + 9T λ (T = number of tracks) |
| Row pitch (row height − 8 λ shared rail) | vertical | 74, 79, 85, 77 λ (rows 0-4) |

### 1.7 Item 3 - functional simulation of every block (schematic)

Every leaf cell and every hierarchical block was simulated in NGSPICE with **all** input combinations, applied in binary counting order (one vector per 1 ns for leaf cells, per 2 ns for the blocks, 50 ps input edges, every output loaded by the 20λ/10λ inverter). At the end of each vector every output is compared with the Boolean function of the block and must be a valid logic level (< 0.2 VDD or > 0.8 VDD). The inputs of `CLA_ENGINE` and `SUM_BLOCK` are the P/G and carry signals of all 512 (A, B, Cin) combinations, so these blocks see exactly the input combinations that occur in the adder.

| Block | Vectors (exhaustive) | Output checks | Errors | Invalid levels | Slowest output, worst t_pd (ps) |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `INV` | 2 | 2 | **0** | 0 | Y: 41.1 |
| `AND2` | 4 | 4 | **0** | 0 | Y: 124.2 |
| `OR2` | 4 | 4 | **0** | 0 | Y: 85.6 |
| `XOR2_OPT` | 4 | 4 | **0** | 0 | Y: 141.0 |
| `XOR2_FROM_CB` | 4 | 4 | **0** | 0 | Y: 63.0 |
| `MUX21_TG` | 8 | 8 | **0** | 0 | Y: 35.3 |
| `PG_JOINT_11T` | 4 | 8 | **0** | 0 | P: 118.7 |
| `CARRY_STAGE_6T` | 8 | 8 | **0** | 0 | Cout_B: 142.9 |
| `CARRY_STAGE` | 8 | 16 | **0** | 0 | Cout: 245.5 |
| `CARRY_STAGE_AOI321` | 32 | 64 | **0** | 0 | Cout: 245.5 |
| `PG_BLOCK_4BIT` | 256 | 2048 | **0** | 0 | P3: 127.2 |
| `CLA_ENGINE` | 512 | 2560 | **0** | 0 | C4_OUT: 293.4 |
| `SUM_BLOCK` | 512 | 2048 | **0** | 0 | S3: 182.5 |
| `CLA_4BIT` | 512 | 2560 | **0** | 0 | S3: 386.6 |

All blocks are functionally correct. The waveforms show inputs (lower traces) and outputs (upper traces), offset by 2 V each; for the blocks with 256/512 vectors the last 32 vectors are plotted (operand A = 1111, where every carry is exercised).

![INV schematic](layout/images/plots/q1_3_inv_schematic.png)

![AND2 schematic](layout/images/plots/q1_3_and2_schematic.png)

![OR2 schematic](layout/images/plots/q1_3_or2_schematic.png)

![XOR2_OPT schematic](layout/images/plots/q1_3_xor2_opt_schematic.png)

![XOR2_FROM_CB schematic](layout/images/plots/q1_3_xor2_from_cb_schematic.png)

![MUX21_TG schematic](layout/images/plots/q1_3_mux21_tg_schematic.png)

![PG_JOINT_11T schematic](layout/images/plots/q1_3_pg_joint_11t_schematic.png)

![CARRY_STAGE_6T schematic](layout/images/plots/q1_3_carry_stage_6t_schematic.png)

![CARRY_STAGE schematic](layout/images/plots/q1_3_carry_stage_schematic.png)

![CARRY_STAGE_AOI321 schematic](layout/images/plots/q1_3_carry_stage_aoi321_schematic.png)

![PG_BLOCK_4BIT schematic](layout/images/plots/q1_3_pg_block_4bit_schematic.png)

![CLA_ENGINE schematic](layout/images/plots/q1_3_cla_engine_schematic.png)

![SUM_BLOCK schematic](layout/images/plots/q1_3_sum_block_schematic.png)

![CLA_4BIT schematic](layout/images/plots/q1_3_cla_4bit_schematic.png)

### 1.8 Item 5 - every block after layout: extraction and comparison with the schematic

Every block was laid out in magic (DRC 0, LVS match, section 3 and 4), extracted with all parasitic capacitances and drawn junction areas, and the **extracted netlist was simulated with exactly the same exhaustive stimulus and loads** as the schematic above. *Worst t_pd* is the largest 50 %-50 % delay from the input edge to the last crossing of an output that changes, over all applied transitions; *P_avg* is the average supply power over the whole exhaustive run.

| Block | Errors sch / post | Slowest output | Worst t_pd schematic (ps) | Worst t_pd post-layout (ps) | Change | P_avg schematic (µW) | P_avg post-layout (µW) | Change |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `INV` | 0 / 0 | Y | 41.1 | 44.7 | +9 % | 9.1 | 9.4 | +3 % |
| `AND2` | 0 / 0 | Y | 124.2 | 156.0 | +26 % | 7.0 | 7.5 | +8 % |
| `OR2` | 0 / 0 | Y | 85.6 | 108.7 | +27 % | 8.0 | 9.1 | +14 % |
| `XOR2_OPT` | 0 / 0 | Y | 141.0 | 173.6 | +23 % | 20.2 | 25.6 | +27 % |
| `XOR2_FROM_CB` | 0 / 0 | Y | 63.0 | 82.9 | +32 % | 7.5 | 9.3 | +24 % |
| `MUX21_TG` | 0 / 0 | Y | 35.3 | 36.7 | +4 % | 3.0 | 3.0 | +0 % |
| `PG_JOINT_11T` | 0 / 0 | P | 118.7 | 145.0 | +22 % | 22.9 | 30.1 | +31 % |
| `CARRY_STAGE_6T` | 0 / 0 | Cout_B | 142.9 | 161.4 | +13 % | 19.5 | 21.6 | +11 % |
| `CARRY_STAGE` | 0 / 0 | Cout | 245.5 | 288.4 | +17 % | 40.7 | 46.5 | +14 % |
| `CARRY_STAGE_AOI321` | 0 / 0 | Cout | 245.5 | 299.0 | +22 % | 65.0 | 79.2 | +22 % |
| `PG_BLOCK_4BIT` | 0 / 0 | P3 | 127.2 | 157.9 | +24 % | 26.5 | 32.7 | +24 % |
| `CLA_ENGINE` | 0 / 0 | C2 | 284.0 | 382.1 | +35 % | 24.0 | 30.5 | +27 % |
| `SUM_BLOCK` | 0 / 0 | S3 | 182.5 | 246.5 | +35 % | 24.7 | 33.5 | +35 % |
| `CLA_4BIT` | 0 / 0 | S2 | 384.4 | 564.9 | +47 % | 51.7 | 80.5 | +56 % |

Per output, hierarchical blocks (worst / mean delay over all output changes, ps):

| Block | Output | Worst sch | Worst post | Mean sch | Mean post |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `PG_BLOCK_4BIT` | P0 | 126.1 | 157.8 | 57.8 | 71.7 |
| `PG_BLOCK_4BIT` | P1 | 126.1 | 157.8 | 57.8 | 71.8 |
| `PG_BLOCK_4BIT` | P2 | 126.1 | 157.8 | 57.8 | 71.8 |
| `PG_BLOCK_4BIT` | P3 | 127.2 | 157.9 | 58.7 | 71.8 |
| `PG_BLOCK_4BIT` | G0 | 92.0 | 125.1 | 26.2 | 29.7 |
| `PG_BLOCK_4BIT` | G1 | 92.0 | 126.6 | 25.7 | 29.0 |
| `PG_BLOCK_4BIT` | G2 | 92.0 | 123.5 | 24.6 | 27.4 |
| `PG_BLOCK_4BIT` | G3 | 24.3 | 25.8 | 22.9 | 24.2 |
| `CLA_ENGINE` | C1_B | 134.5 | 165.1 | 85.1 | 101.8 |
| `CLA_ENGINE` | C2 | 284.0 | 382.1 | 206.5 | 283.4 |
| `CLA_ENGINE` | C3_1 | 194.1 | 268.6 | 136.6 | 186.2 |
| `CLA_ENGINE` | C2_B | 212.7 | 273.4 | 125.6 | 166.1 |
| `CLA_ENGINE` | C4_OUT | 293.4 | 378.2 | 233.5 | 316.7 |
| `SUM_BLOCK` | S0 | 137.0 | 175.9 | 90.4 | 113.4 |
| `SUM_BLOCK` | S1 | 147.8 | 184.8 | 87.7 | 107.6 |
| `SUM_BLOCK` | S2 | 72.8 | 84.1 | 55.7 | 63.7 |
| `SUM_BLOCK` | S3 | 182.5 | 246.5 | 141.4 | 188.7 |
| `CLA_4BIT` | S0 | 127.7 | 168.1 | 87.6 | 112.2 |
| `CLA_4BIT` | S1 | 287.0 | 441.1 | 151.0 | 240.6 |
| `CLA_4BIT` | S2 | 384.4 | 564.9 | 226.7 | 361.9 |
| `CLA_4BIT` | S3 | 386.6 | 560.9 | 328.9 | 504.1 |
| `CLA_4BIT` | Cout | 339.3 | 479.0 | 238.3 | 356.3 |

Every extracted block computes the same function as its schematic (0 errors in total). Layout parasitics slow the leaf cells by 4-32 % (only the cell-internal wiring and the drawn junctions are added) and the routed blocks by 24-47 %, because the block-level wires add load to the carry nodes (largest on `C2` and the upper sum bits of `CLA_4BIT`, the critical path of section 1.3). The waveforms overlay schematic (`_sch`) and post-layout (`_post`) outputs for the same stimulus. For `CLA_4BIT` the exhaustive set contains operand transitions that are slower than the Item-9 vector (564.9 ps here against 455.5 ps for C0 toggling with A = 1111, B = 0000): they change all P/G signals and then C2, the same paths that set the verified clock of the pipelined adder (section 2 of the design summary).

![INV schematic vs post-layout](layout/images/plots/q1_5_inv_sch_vs_post.png)

![AND2 schematic vs post-layout](layout/images/plots/q1_5_and2_sch_vs_post.png)

![OR2 schematic vs post-layout](layout/images/plots/q1_5_or2_sch_vs_post.png)

![XOR2_OPT schematic vs post-layout](layout/images/plots/q1_5_xor2_opt_sch_vs_post.png)

![XOR2_FROM_CB schematic vs post-layout](layout/images/plots/q1_5_xor2_from_cb_sch_vs_post.png)

![MUX21_TG schematic vs post-layout](layout/images/plots/q1_5_mux21_tg_sch_vs_post.png)

![PG_JOINT_11T schematic vs post-layout](layout/images/plots/q1_5_pg_joint_11t_sch_vs_post.png)

![CARRY_STAGE_6T schematic vs post-layout](layout/images/plots/q1_5_carry_stage_6t_sch_vs_post.png)

![CARRY_STAGE schematic vs post-layout](layout/images/plots/q1_5_carry_stage_sch_vs_post.png)

![CARRY_STAGE_AOI321 schematic vs post-layout](layout/images/plots/q1_5_carry_stage_aoi321_sch_vs_post.png)

![PG_BLOCK_4BIT schematic vs post-layout](layout/images/plots/q1_5_pg_block_4bit_sch_vs_post.png)

![CLA_ENGINE schematic vs post-layout](layout/images/plots/q1_5_cla_engine_sch_vs_post.png)

![SUM_BLOCK schematic vs post-layout](layout/images/plots/q1_5_sum_block_sch_vs_post.png)

![CLA_4BIT schematic vs post-layout](layout/images/plots/q1_5_cla_4bit_sch_vs_post.png)

### 1.9 Item 4 - flip-flop waveforms and setup / hold characterisation plots

Waveforms: data pattern on D, 1 GHz clock, Q of the schematic and of the extracted flip-flop overlaid. Sweeps: clock-to-Q delay as the data edge moves towards the clock edge (setup: D changes *before* the edge; hold: the new D is applied early and changes back *after* the edge). A value of 0 means the wrong value was captured. Setup / hold time = the offset at which clock-to-Q has grown by 10 % (values in section 1.2).

![tspc_dff_in wave](layout/images/plots/q1_4_tspc_dff_in_wave.png)

![tspc_dff_in setup_sweep](layout/images/plots/q1_4_tspc_dff_in_setup_sweep.png)

![tspc_dff_in hold_sweep](layout/images/plots/q1_4_tspc_dff_in_hold_sweep.png)

![tspc_dff_out wave](layout/images/plots/q1_4_tspc_dff_out_wave.png)

![tspc_dff_out setup_sweep](layout/images/plots/q1_4_tspc_dff_out_setup_sweep.png)

![tspc_dff_out hold_sweep](layout/images/plots/q1_4_tspc_dff_out_hold_sweep.png)

### 1.10 Items 6, 8 and 10 - complete adder waveforms at the maximum verified clock

Complete pipelined adder (9 input registers, CLA core, 5 output registers, 20λ/10λ load on every output). Each vector is launched at clock edge *i* and its sum must be at the outputs before edge *i+2* (Fig. 1(iii)); the dotted lines mark the sampling instants and the expected sums are written above them. Schematic at its highest verified clock (1.923 GHz, 520 ps) and the extracted layout at its highest verified clock (1.333 GHz, 750 ps); the 1 GHz runs are in section 7.

![schematic 1.923 GHz](layout/images/wave_pre_520ps.png)

![schematic 1.923 GHz (ngspice)](layout/images/wave_pre_520ps_ngspice.png)

![post-layout 1.333 GHz](layout/images/wave_post_750ps.png)

![post-layout 1.333 GHz (ngspice)](layout/images/wave_post_750ps_ngspice.png)

### 1.11 Item 9 - critical-path waveforms

A = 1111, B = 0000, C0 rising at 1 ns and falling at 3 ns (section 1.3 for the measured delays). The zoom shows the slowest transition (C0 falling: S2 and S3 rise last).

![item 9 schematic vs post-layout](layout/images/plots/q1_9_item9_sch_vs_post.png)

![item 9 post-layout](layout/images/plots/q1_9_item9_post.png)

![item 9 post-layout zoom](layout/images/plots/q1_9_item9_post_zoom.png)

### 1.12 Item 11 - supply power waveform

Instantaneous supply power VDD·I(VDD) and its running average for the waveform runs of section 1.10 (post-layout at 1.333 GHz, schematic at 1.923 GHz). These short runs use vectors chosen to switch every output, so their average is higher than P_avg of section 1.1, which is averaged over all 512 vectors.

![power post-layout](layout/images/plots/q1_11_power_post_750ps.png)

![power schematic](layout/images/plots/q1_11_power_pre_520ps.png)


## 2. Layout methodology

All layouts open directly in magic: `cd layout/mag_v3 && magic -T ../../SCN6M_DEEP.09.tech27 CLA_ADDER_4BIT`.

### 2.1 Hierarchy ("make the individual blocks and instantiate them")

* **Leaf cells** (`layout/mag_v3/<CELL>.mag`): one layout per transistor-level subcircuit
  (TSPC_DFF_IN, TSPC_DFF_OUT, PG_JOINT_11T, CARRY_STAGE_6T, CARRY_STAGE, CARRY_STAGE_AOI321,
  XOR2_OPT, XOR2_FROM_CB, XOR4T_TG, MUX21_TG, OR2, INV, AND2).
* **Blocks** (`PG_BLOCK_4BIT`, `CLA_ENGINE`, `SUM_BLOCK`, `CLA_4BIT`) and the **top cell**
  `CLA_ADDER_4BIT.mag` contain only `use` instances of leaf cells plus routing; the top
  instantiates the 14 TSPC registers and the 17 CLA-core cells.
* Inside a block every instance is a **row variant** of its leaf cell,
  `<CELL>__T<t>n<hn>p<hp>b<pb>t<pt>x<k>`: identical transistors and Euler ordering, rendered for the
  row it sits in (t tracks, NMOS/PMOS row heights hn/hp, grid padding pb/pt) and for its x offset k
  (pins re-chosen so they land on the routing grid wherever the cell sits).  Every variant is
  DRC- and LVS-checked on creation.

### 2.2 Leaf-cell architecture (Euler-path standard cells with a two-layer channel)

```
 VDD rail  (metal1, 8 lambda, shared with the mirrored neighbour row)
 PMOS row  (top aligned, in n-well; height = tallest PMOS in the row; folded above 12 lambda)
 P via level   (metal1 -> metal2, one via per contact column)
 T channel tracks, pitch 9 lambda, each one a metal1 track AND a metal3 track at the same y
 N via level
 NMOS row  (bottom aligned; height = tallest NMOS in the row)
 VSS rail
```

* **Euler paths / diffusion sharing.**  For each row the transistor graph (nets = vertices,
  devices = edges) is decomposed into a minimum number of trails by exhaustive DFS.  Devices
  consecutive on a trail share source/drain diffusion; stack-internal nodes with no other
  connection get **no contact at all** (minimum junction area and capacitance).
* **P/N gate alignment.**  A dynamic program interleaves the P and N gate sequences so P and N
  gates driven by the same signal share one straight poly column.
* **Two-layer channel ("splitting the metals into multiple levels").**  Contacts reach the
  channel on vertical metal2 stubs.  Nets that touch a gate must use a metal1 track (poly
  contacts land on metal1); nets that connect only diffusion contacts may instead use a
  **metal3 track stacked directly above a metal1 track** (stub ends in a metal2->metal3 via).
  An exact backtracking search assigns (track, layer) with the vertical constraints (P stub above
  N stub within 9 lambda), same-layer interval separation and 9-lambda separation of all metal2
  via pads on a track.  This halves the channel height of the busiest cells (AOI321 6 -> 4
  tracks, PG/MUX 5 -> 3) - shorter poly gates, shorter metal2 stubs, less capacitance and area.
* **Device folding.**  The AOI321 PMOS (1.98 um) is split into two 0.99 um fingers that share
  their drain, roughly halving the drain junction area on the critical `C2_B` node.
* **Pins** are metal4 pads (`m4c`) on the 9-lambda block routing grid; for metal1 nets a
  metal1->metal3 stack sits 5 lambda beside the pin (a via stacked on that stack would destroy it
  in magic).

### 2.3 Block level: placement, routing, power

* **Rows** of abutted cells, alternate rows mirrored so VDD/VSS rails are shared.  Each row's
  track count and NMOS/PMOS heights are the maxima of its own cells, and only the padding needed
  to put that row's pins on the routing grid (0-8 lambda) is added - no global fixed template.
* **True cell widths**: cells abut at their minimum width; the pins of each instance are
  re-chosen for its x offset (previously every cell was rounded up to a multiple of 9 lambda).
* **Placement**: simulated annealing on weighted half-perimeter wirelength + area.  The critical
  cone - operand registers of bits 0/1 -> PG0/PG1 -> AOI321 -> C2/C2_B -> S2/S3/C4 multiplexers
  (`a0_reg..b1_reg, cin_reg, P0, P1, G0, G1, C2, C2_B, C3, C4, S2, S3`) - carries 16x weight.
  The annealer result depends on its random seed, the row count and the area weight; for the final
  design these were swept (100 placements of the top cell) and the
  fastest post-layout candidate among the smallest placements was kept (5 rows, section 8.3).
* **Routing**: PathFinder negotiated-congestion router on metal4 (horizontal) and metal5
  (vertical), pitch 9 lambda (any two nets on different grid nodes are DRC-correct by
  construction); critical nets are routed first.  Leaf cells use poly, metal1, metal2 and metal3,
  so the block router owns metal4/metal5 entirely.
* **Power**: continuous metal1 rails per row, joined by one tight metal2 strap pair on the left
  block edge (two pairs on both edges in v1/v2).

### 2.4 Layout revisions (speed and area)

| Revision | Main change | Top-cell core (lambda) | Post-layout |
| :--- | :--- | :---: | :--- |
| v1 | 6 tracks everywhere, two staggered via levels per row, 5-lambda metal1 tracks, H = 134 | 522 x 512 = 267 k | internal wiring 2-3x gate load; fails at 1 GHz |
| v2 | single via level, 3-lambda tracks, per-row track count, H = 62 + 9T | 567 x 395 = 224 k | 512/512 at 1.111 GHz |
| v3 | two-layer (metal1 + metal3) channel, metal4/metal5 block routing, per-row device heights and grid padding, true cell widths, single strap pair, 16x critical-cone placement weight | 537 x 315 = 169 k | 512/512 up to 1.149 GHz |
| v3, revision 2 (final) | same cell style; resized registers, re-ordered AOI321 pull-down, smaller C2 inverter, S2 input buffer, placement sweep (5 rows) | see section 4 | sections 7 and 8.3 |

Only the final layout (`layout/mag_v3/`) is included here; the earlier revisions (v1, v2, v3 before revision 2) are summarised with their results in section 8.


## 3. Leaf cells (individual blocks)

| Cell | Tracks | Nets on metal3 tracks | Size (um) | Area (um^2) | FETs | Euler P-row | Euler N-row | DRC | LVS |
| :--- | :---: | :--- | :---: | :---: | :---: | :--- | :--- | :---: | :---: |
| `TSPC_DFF_IN` | 3 | Q | 8.91 x 8.01 | 71.4 | 11 | X1-MP1-VDD-MP3_f0-Q_B-MP3_f1-VDD-MP_INV_f0-Q-MP_INV_f1-VDD-MP2-X2 | X1-MN1-V1-MN2-VSS-MN4-V2-MN3-X2 / Q_B-MN5-V3-MN6-VSS-MN_INV-Q | 0 | OK |
| `TSPC_DFF_OUT` | 3 | Q | 7.29 x 8.01 | 58.4 | 11 | X1-MP1-VDD-MP2-X2 / Q_B-MP3-VDD-MP_INV-Q | X1-MN1-V1-MN2-VSS-MN4-V2-MN3-X2 / Q_B-MN5-V3-MN6-VSS-MN_INV-Q | 0 | OK |
| `PG_JOINT_11T` | 3 | P, G, B_BAR | 5.67 x 8.01 | 45.4 | 11 | A_BAR-MP_INVA-VDD-MP_INVB-B_BAR-MP_TG2-P-MP_TG1-B-MP_G-G | A_BAR-MN_INVA-VSS-MN_INVB-B_BAR-MN_TG2-P-MN_TG1-B-MN_G-G-MN_PULL-VSS | 0 | OK |
| `CARRY_STAGE_6T` | 3 | Cout_B | 4.05 x 8.01 | 32.4 | 6 | VDD-MP_G-m2-MP_P-Cout_B-MP_C-m2 | VSS-MN_P-m1-MN_C-Cout_B-MN_G-VSS | 0 | OK |
| `CARRY_STAGE` | 3 | m2 | 5.67 x 8.01 | 45.4 | 8 | m2-MP_P-Cout_B-MP_C-m2-MP_G-VDD-MP_INV-Cout | VSS-MN_P-m1-MN_C-Cout_B-MN_G-VSS-MN_INV-Cout | 0 | OK |
| `CARRY_STAGE_AOI321` | 4 | m_p1, m_mid, Cout | 10.53 x 8.82 | 92.9 | 12 | m_top-MP_G1_f0-VDD-MP_G1_f1-m_top-MP_P1_f0-Cout_B-MP_P1_f1-m_top-MP_G0_f0-m_mid-MP_P0_f0-Cout_B-MP_P0_f1-m_mid-MP_C0_f0-Cout_B-MP_C0_f1-m_mid-MP_G0_f1-m_top / VDD-MP_INV-Cout | Cout_B-MN_G1-VSS-MN_P1-m_p1-MN_P0-m_c0-MN_C0-Cout_B-MN_G0-m_p1 / VSS-MN_INV-Cout | 0 | OK |
| `XOR2_OPT` | 3 | Y, B_BAR | 4.86 x 8.01 | 38.9 | 8 | A_BAR-MP_INVA-VDD-MP_INVB-B_BAR-MP_TG2-Y-MP_TG1-B | A_BAR-MN_INVA-VSS-MN_INVB-B_BAR-MN_TG2-Y-MN_TG1-B | 0 | OK |
| `XOR2_FROM_CB` | 3 | Y, B | 4.86 x 8.01 | 38.9 | 8 | A_BAR-MP_INVA-VDD-MP_INVB-B-MP_TG1-Y-MP_TG2-B_BAR | A_BAR-MN_INVA-VSS-MN_INVB-B-MN_TG1-Y-MN_TG2-B_BAR | 0 | OK |
| `XOR4T_TG` | 3 | Y | 4.86 x 8.01 | 38.9 | 4 | C-MP_INV-Y-MP_TG-P | C_B-MN_INV-Y-MN_TG-P | 0 | OK |
| `MUX21_TG` | 3 | Y, D0 | 4.86 x 8.01 | 38.9 | 4 | D0-MP0-Y-MP1-D1 | D0-MN0-Y-MN1-D1 | 0 | OK |
| `OR2` | 2 | Y | 4.05 x 7.20 | 29.2 | 6 | nor_out-MP2-m_or-MP1-VDD-MP3-Y | Y-MN3-VSS-MN2-nor_out-MN1-VSS | 0 | OK |
| `INV` | 1 | Y | 3.24 x 6.39 | 20.7 | 2 | Y-MP-VDD | Y-MN-VSS | 0 | OK |
| `AND2` | 2 | Y | 3.24 x 7.20 | 23.3 | 6 | VDD-MP1-NAND_OUT-MP2-VDD-MP3-Y | NAND_OUT-MN1-MID-MN2-VSS-MN3-Y | 0 | OK |

Euler strings list diffusion nodes and devices left to right; ` / ` marks a diffusion break.  Devices wider than the 12-lambda PMOS row (AOI321 PMOS 1.98 um; TSPC_DFF_IN MP3 1.44 um and MP_INV 1.62 um) are folded into fingers (`_f0`, `_f1`).

### TSPC_DFF_IN

![TSPC_DFF_IN](layout/images/TSPC_DFF_IN.png)

* Layout: [`layout/mag_v3/TSPC_DFF_IN.mag`](layout/mag_v3/TSPC_DFF_IN.mag), extracted netlist: [`TSPC_DFF_IN_pex.spice`](layout/mag_v3/TSPC_DFF_IN_pex.spice)
* Channel tracks used: 3; track assignment: `{'Q_B': 1, 'X2': 0, 'X1': 1, 'D': 0, 'CLK': 2, 'Q': 0}`; layer per net (1 = metal1, 3 = metal3): `{'Q_B': 1, 'X2': 1, 'X1': 1, 'D': 1, 'CLK': 1, 'Q': 3}`
* Largest extracted net capacitances (wiring + junction-free routing parasitics): VDD 4.60 fF, CLK 3.10 fF, a_33_11# 2.99 fF, a_40_65# 2.77 fF, a_2_11# 1.69 fF

### TSPC_DFF_OUT

![TSPC_DFF_OUT](layout/images/TSPC_DFF_OUT.png)

* Layout: [`layout/mag_v3/TSPC_DFF_OUT.mag`](layout/mag_v3/TSPC_DFF_OUT.mag), extracted netlist: [`TSPC_DFF_OUT_pex.spice`](layout/mag_v3/TSPC_DFF_OUT_pex.spice)
* Channel tracks used: 3; track assignment: `{'X2': 1, 'Q_B': 0, 'X1': 0, 'D': 1, 'CLK': 2, 'Q': 0}`; layer per net (1 = metal1, 3 = metal3): `{'X2': 1, 'Q_B': 1, 'X1': 1, 'D': 1, 'CLK': 1, 'Q': 3}`
* Largest extracted net capacitances (wiring + junction-free routing parasitics): VDD 3.94 fF, a_33_11# 2.42 fF, CLK 2.35 fF, a_43_11# 2.19 fF, a_2_11# 1.46 fF

### PG_JOINT_11T

![PG_JOINT_11T](layout/images/PG_JOINT_11T.png)

* Layout: [`layout/mag_v3/PG_JOINT_11T.mag`](layout/mag_v3/PG_JOINT_11T.mag), extracted netlist: [`PG_JOINT_11T_pex.spice`](layout/mag_v3/PG_JOINT_11T_pex.spice)
* Channel tracks used: 3; track assignment: `{'B': 1, 'A_BAR': 0, 'A': 2, 'P': 2, 'G': 0, 'B_BAR': 0}`; layer per net (1 = metal1, 3 = metal3): `{'B': 1, 'A_BAR': 1, 'A': 1, 'P': 3, 'G': 3, 'B_BAR': 3}`
* Largest extracted net capacitances (wiring + junction-free routing parasitics): B 3.73 fF, VDD 3.37 fF, a_2_11# 3.34 fF, A 3.15 fF, P 1.67 fF

### CARRY_STAGE_6T

![CARRY_STAGE_6T](layout/images/CARRY_STAGE_6T.png)

* Layout: [`layout/mag_v3/CARRY_STAGE_6T.mag`](layout/mag_v3/CARRY_STAGE_6T.mag), extracted netlist: [`CARRY_STAGE_6T_pex.spice`](layout/mag_v3/CARRY_STAGE_6T_pex.spice)
* Channel tracks used: 3; track assignment: `{'G': 0, 'P': 1, 'Cin': 1, 'm2': 2, 'Cout_B': 0}`; layer per net (1 = metal1, 3 = metal3): `{'G': 1, 'P': 1, 'Cin': 1, 'm2': 1, 'Cout_B': 3}`
* Largest extracted net capacitances (wiring + junction-free routing parasitics): VDD 2.28 fF, Cout_B 1.56 fF, a_10_65# 1.39 fF, G 1.37 fF, P 1.28 fF

### CARRY_STAGE

![CARRY_STAGE](layout/images/CARRY_STAGE.png)

* Layout: [`layout/mag_v3/CARRY_STAGE.mag`](layout/mag_v3/CARRY_STAGE.mag), extracted netlist: [`CARRY_STAGE_pex.spice`](layout/mag_v3/CARRY_STAGE_pex.spice)
* Channel tracks used: 3; track assignment: `{'Cout_B': 0, 'P': 1, 'Cin': 1, 'G': 2, 'm2': 2, 'Cout': 1}`; layer per net (1 = metal1, 3 = metal3): `{'Cout_B': 1, 'P': 1, 'Cin': 1, 'G': 1, 'm2': 3, 'Cout': 1}`
* Largest extracted net capacitances (wiring + junction-free routing parasitics): VDD 3.18 fF, Cout_B 2.39 fF, G 1.45 fF, Cout 1.24 fF, Cin 1.17 fF

### CARRY_STAGE_AOI321

![CARRY_STAGE_AOI321](layout/images/CARRY_STAGE_AOI321.png)

* Layout: [`layout/mag_v3/CARRY_STAGE_AOI321.mag`](layout/mag_v3/CARRY_STAGE_AOI321.mag), extracted netlist: [`CARRY_STAGE_AOI321_pex.spice`](layout/mag_v3/CARRY_STAGE_AOI321_pex.spice)
* Channel tracks used: 4; track assignment: `{'Cout_B': 1, 'G1': 2, 'P1': 0, 'G0': 0, 'P0': 2, 'Cin': 2, 'm_top': 3, 'm_p1': 0, 'm_mid': 1, 'Cout': 1}`; layer per net (1 = metal1, 3 = metal3): `{'Cout_B': 1, 'G1': 1, 'P1': 1, 'G0': 1, 'P0': 1, 'Cin': 1, 'm_top': 1, 'm_p1': 3, 'm_mid': 3, 'Cout': 3}`
* Largest extracted net capacitances (wiring + junction-free routing parasitics): Cout_B 6.41 fF, VDD 5.68 fF, a_2_71# 3.94 fF, a_46_71# 3.30 fF, G0 2.13 fF

### XOR2_OPT

![XOR2_OPT](layout/images/XOR2_OPT.png)

* Layout: [`layout/mag_v3/XOR2_OPT.mag`](layout/mag_v3/XOR2_OPT.mag), extracted netlist: [`XOR2_OPT_pex.spice`](layout/mag_v3/XOR2_OPT_pex.spice)
* Channel tracks used: 3; track assignment: `{'B': 1, 'A_BAR': 0, 'A': 2, 'Y': 0, 'B_BAR': 0}`; layer per net (1 = metal1, 3 = metal3): `{'B': 1, 'A_BAR': 1, 'A': 1, 'Y': 3, 'B_BAR': 3}`
* Largest extracted net capacitances (wiring + junction-free routing parasitics): B 3.15 fF, VDD 2.83 fF, a_2_11# 2.64 fF, A 2.15 fF, Y 1.73 fF

### XOR2_FROM_CB

![XOR2_FROM_CB](layout/images/XOR2_FROM_CB.png)

* Layout: [`layout/mag_v3/XOR2_FROM_CB.mag`](layout/mag_v3/XOR2_FROM_CB.mag), extracted netlist: [`XOR2_FROM_CB_pex.spice`](layout/mag_v3/XOR2_FROM_CB_pex.spice)
* Channel tracks used: 3; track assignment: `{'B_BAR': 1, 'A_BAR': 0, 'A': 2, 'Y': 0, 'B': 0}`; layer per net (1 = metal1, 3 = metal3): `{'B_BAR': 1, 'A_BAR': 1, 'A': 1, 'Y': 3, 'B': 3}`
* Largest extracted net capacitances (wiring + junction-free routing parasitics): B_BAR 3.18 fF, VDD 2.95 fF, A 2.48 fF, a_2_11# 2.25 fF, Y 1.71 fF

### XOR4T_TG

![XOR4T_TG](layout/images/XOR4T_TG.png)

* Layout: [`layout/mag_v3/XOR4T_TG.mag`](layout/mag_v3/XOR4T_TG.mag), extracted netlist: [`XOR4T_TG_pex.spice`](layout/mag_v3/XOR4T_TG_pex.spice)
* Channel tracks used: 3; track assignment: `{'C': 1, 'C_B': 0, 'P': 2, 'Y': 0}`; layer per net (1 = metal1, 3 = metal3): `{'C': 1, 'C_B': 1, 'P': 1, 'Y': 3}`
* Largest extracted net capacitances (wiring + junction-free routing parasitics): VDD 2.49 fF, P 2.34 fF, C 2.09 fF, C_B 1.59 fF, Y 1.45 fF

### MUX21_TG

![MUX21_TG](layout/images/MUX21_TG.png)

* Layout: [`layout/mag_v3/MUX21_TG.mag`](layout/mag_v3/MUX21_TG.mag), extracted netlist: [`MUX21_TG_pex.spice`](layout/mag_v3/MUX21_TG_pex.spice)
* Channel tracks used: 3; track assignment: `{'S': 0, 'S_B': 1, 'Y': 1, 'D0': 0, 'D1': 2}`; layer per net (1 = metal1, 3 = metal3): `{'S': 1, 'S_B': 1, 'Y': 3, 'D0': 3, 'D1': 1}`
* Largest extracted net capacitances (wiring + junction-free routing parasitics): VDD 2.49 fF, Y 1.88 fF, D1 1.69 fF, S_B 1.63 fF, S 1.61 fF

### OR2

![OR2](layout/images/OR2.png)

* Layout: [`layout/mag_v3/OR2.mag`](layout/mag_v3/OR2.mag), extracted netlist: [`OR2_pex.spice`](layout/mag_v3/OR2_pex.spice)
* Channel tracks used: 2; track assignment: `{'nor_out': 0, 'B': 1, 'A': 1, 'Y': 0}`; layer per net (1 = metal1, 3 = metal3): `{'nor_out': 1, 'B': 1, 'A': 1, 'Y': 3}`
* Largest extracted net capacitances (wiring + junction-free routing parasitics): VDD 2.18 fF, a_7_29# 2.14 fF, B 1.18 fF, Y 1.13 fF, A 1.01 fF

### INV

![INV](layout/images/INV.png)

* Layout: [`layout/mag_v3/INV.mag`](layout/mag_v3/INV.mag), extracted netlist: [`INV_pex.spice`](layout/mag_v3/INV_pex.spice)
* Channel tracks used: 1; track assignment: `{'A': 0, 'Y': 0}`; layer per net (1 = metal1, 3 = metal3): `{'A': 1, 'Y': 3}`
* Largest extracted net capacitances (wiring + junction-free routing parasitics): VDD 1.56 fF, Y 0.63 fF, A 0.56 fF, VSS 0.31 fF

### AND2

![AND2](layout/images/AND2.png)

* Layout: [`layout/mag_v3/AND2.mag`](layout/mag_v3/AND2.mag), extracted netlist: [`AND2_pex.spice`](layout/mag_v3/AND2_pex.spice)
* Channel tracks used: 2; track assignment: `{'NAND_OUT': 0, 'A': 1, 'B': 1, 'Y': 0}`; layer per net (1 = metal1, 3 = metal3): `{'NAND_OUT': 1, 'A': 1, 'B': 1, 'Y': 3}`
* Largest extracted net capacitances (wiring + junction-free routing parasitics): VDD 1.98 fF, a_2_11# 1.96 fF, B 1.12 fF, A 0.99 fF, Y 0.84 fF

## 4. Hierarchical blocks

| Block | Rows (tracks) | Size (um) | Area (um^2) | FETs | Routed nets | Wirelength (um) | Vias | DRC | LVS |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `PG_BLOCK_4BIT` | 1 (3) | 24.21 x 7.38 | 179 | 44 | 0 | 0.0 | 0 | 0 | OK |
| `CLA_ENGINE` | 2 (4,3) | 22.68 x 14.94 | 339 | 44 | 11 | 99.6 | 8 | 0 | OK |
| `SUM_BLOCK` | 2 (3,3) | 17.82 x 12.96 | 231 | 36 | 5 | 42.9 | 6 | 0 | OK |
| `CLA_4BIT` | 3 (3,3,4) | 31.50 x 22.14 | 697 | 124 | 18 | 303.8 | 41 | 0 | OK |
| `CLA_ADDER_4BIT` | 5 (3,3,4,3,3) | 43.38 x 35.73 | 1550 | 278 | 32 | 872.4 | 80 | 0 | OK |

### PG_BLOCK_4BIT

![PG_BLOCK_4BIT](layout/images/PG_BLOCK_4BIT.png)

Row contents (bottom to top):

* row 0 (normal, T=3): `XPG0`, `XPG1`, `XPG2`, `XPG3`

### CLA_ENGINE

![CLA_ENGINE](layout/images/CLA_ENGINE.png)

Row contents (bottom to top):

* row 0 (normal, T=4): `XMUX_C4`, `XC2`, `XC1`
* row 1 (mirrored, T=3): `XC4_0`, `XC4_1`, `XOR_C31`

### SUM_BLOCK

![SUM_BLOCK](layout/images/SUM_BLOCK.png)

Row contents (bottom to top):

* row 0 (normal, T=3): `XINV_S2`, `XINV_P2`, `XS0`, `XS1`
* row 1 (mirrored, T=3): `XMUX_S2`, `XMUX_C3`, `XS3`

### CLA_4BIT

![CLA_4BIT](layout/images/CLA_4BIT.png)

Row contents (bottom to top):

* row 0 (normal, T=3): `XPG3`, `XC4_0`, `XC4_1`, `XOR_C31`, `XINV_S2`, `XPG2`
* row 1 (mirrored, T=3): `XS3`, `XMUX_C3`, `XMUX_C4`, `XMUX_S2`, `XPG0`, `XINV_P2`
* row 2 (normal, T=4): `XS1`, `XPG1`, `XC2`, `XC1`, `XS0`

### CLA_ADDER_4BIT

![CLA_ADDER_4BIT](layout/images/CLA_ADDER_4BIT.png)

Row contents (bottom to top):

* row 0 (normal, T=3): `XCLA_XINV_P2`, `XRA1`, `XRA3`, `XRB3`, `XCLA_XPG2`, `XCLA_XPG3`
* row 1 (mirrored, T=3): `XRB1`, `XCLA_XPG1`, `XRA2`, `XCLA_XMUX_C3`, `XCLA_XS3`, `XRS3`
* row 2 (normal, T=4): `XRB2`, `XCLA_XS1`, `XCLA_XC2`, `XCLA_XMUX_S2`, `XCLA_XMUX_C4`, `XRCO`
* row 3 (mirrored, T=3): `XRB0`, `XCLA_XPG0`, `XCLA_XC1`, `XRS0`, `XRS2`, `XRS1`
* row 4 (normal, T=3): `XCLA_XOR_C31`, `XRA0`, `XCLA_XS0`, `XRC`, `XCLA_XINV_S2`, `XCLA_XC4_0`, `XCLA_XC4_1`

## 5. Post-layout extraction

Extraction is done by magic on the complete hierarchy (`extract all`, `ext2spice cthresh 0`):

* **Devices** come out with their real drawn geometry - W, L and the source/drain area/perimeter
  (`AD/AS/PD/PS`) of the actual shared/unshared diffusion, so junction capacitance in the BSIM3
  model reflects the Euler-path sharing.
* **Parasitic capacitance**: area, fringe (perimeter) and sidewall/coupling capacitance of poly,
  metal1-metal5 to substrate and between overlapping/adjacent layers, using the coefficients of
  the SCN6M_DEEP tech file.  Coupling capacitors between different nets are kept as two-terminal
  capacitors (the netlists contain several hundred of them).
* **Not extracted**: wire resistance.  The longest routed nets are ~60 um of metal4/5
  (0.07 ohm/sq, ~20 ohm) and gate poly runs are <= 7 um (~250 ohm into ~2 fF, ~0.5 ps), which
  is negligible against transistor on-resistances of several kilo-ohms.
* Files: `layout/mag_v3/<CELL>_lvs.spice` (devices only, used for LVS) and
  `layout/mag_v3/<CELL>_pex.spice` (devices + parasitics, used for simulation).  Model names
  `nfet/pfet` are mapped to `CMOSN/CMOSP`; the extracted NMOS bulk `Gnd` is ngspice's ground.

**LVS** - netgen is not installed, so a graph-based
comparator was used: the extracted (hierarchically flattened) netlist and the schematic are reduced
(parallel fingers merged), then compared by iterative Weisfeiler-Lehman colour refinement with
port names fixed.  It was validated with negative tests (moved gate, changed width, moved drain
are all reported as mismatches).


Largest top-level net capacitances (routing level, fF):

| Net | C (fF) |
| :--- | :---: |
| `CLK` | 8.39 |
| `XCLA_G2` | 5.55 |
| `XCLA_C3_1` | 5.35 |
| `XCLA_P2` | 4.37 |
| `XCLA_P3` | 3.65 |
| `S1` | 3.64 |
| `XCLA_S2_1` | 3.52 |
| `b2_reg` | 3.37 |
| `XCLA_G3` | 2.87 |
| `XCLA_C2_B` | 2.81 |
| `XCLA_C2` | 2.47 |
| `XCLA_P0` | 2.30 |
| `XCLA_G0` | 2.12 |

## 6. In-pipeline timing: pre-layout vs post-layout

Same A = 1111, B = 0000, C_in-toggling condition as Item 9, but measured inside the complete pipelined adder: from the clock edge / the input register output `cin_reg` (real register drive instead of an ideal source) to the core outputs, which drive the output registers; the 20L/10L loads sit on the registered outputs.  The official Item-9 numbers are in section 1.3.

| Path | Pre-layout (ps) | Post-layout (ps) | Ratio |
| :--- | :---: | :---: | :---: |
| CLK -> cin_reg (input TSPC clk-to-Q) (rise) | 114.4 | 165.1 | 1.44 |
| CLK -> cin_reg (input TSPC clk-to-Q) (fall) | 131.5 | 174.6 | 1.33 |
| cin_reg -> S0 (rise) | 41.1 | 67.4 | 1.64 |
| cin_reg -> S0 (fall) | 53.0 | 94.0 | 1.77 |
| cin_reg -> S1 (rise) | 86.2 | 173.9 | 2.02 |
| cin_reg -> S1 (fall) | 144.4 | 294.2 | 2.04 |
| cin_reg -> S2 (rise) | 213.9 | 364.7 | 1.70 |
| cin_reg -> S2 (fall) | 268.2 | 445.2 | 1.66 |
| cin_reg -> S3 (rise) | 286.1 | 460.2 | 1.61 |
| cin_reg -> S3 (fall) | 278.9 | 428.2 | 1.54 |
| cin_reg -> C4 (Cout) (rise) | 197.4 | 332.3 | 1.68 |
| cin_reg -> C4 (Cout) (fall) | 200.2 | 293.9 | 1.47 |
| CLK -> Cout_out (output TSPC clk-to-Q) (rise) | 93.8 | 119.0 | 1.27 |
| CLK -> Cout_out (output TSPC clk-to-Q) (fall) | 131.9 | 161.7 | 1.23 |

## 7. Exhaustive (brute-force) functional verification

The brute-force test applies **all 2^9 = 512 input combinations** (A, B in 0..15, C_in in 0..1)
to the complete pipelined adder (9 input TSPC registers, CLA core, 5 output TSPC registers,
mandatory 20L/10L inverter load on every output) and checks every result:

* vector *i* changes the primary inputs 0.4 T before clock edge *i* (50 ps edges), is captured by
  the input registers at edge *i*, propagates through the CLA core, is captured by the output
  registers at edge *i+1*, and the outputs are **sampled 2 ps before edge *i+2***;
* a vector passes only if all five outputs equal A + B + C_in **and** are valid logic levels
  (< 0.36 V or > 1.44 V);
* the vectors are applied in binary counting order of the 9-bit word {A, B, C_in} (0+0+0, 0+0+1, 0+1+0, ...),
  so C_in toggles on every vector;
* the 512 vectors are simulated as 16 chunks of 32, each preceded by the two previous vectors as warm-up,
  so every checked vector sees its real predecessor (short runs keep the ngspice memory use bounded and
  avoid its time-step-resolution abort on long transients);
* the same harness and testbench are used for the pre-layout netlist
  (`netlists/cla_adder_4bit_complete.spice`) and the extracted post-layout netlist.

Note: this harness samples at the output-register boundary (edge *i+2*): the result must be
captured by the output registers one clock after the operands were captured, exactly the timing of
Fig. 1(iii) of the project.  This is stricter than sampling the core outputs late in the cycle, which
is why the verified frequencies are lower than the 2.0 GHz quoted in the first version of
`cla_design_summary.md` (now corrected).


| Netlist | Clock | Period | Errors / 512 | Invalid logic levels | P_avg (mW) |
| :--- | :---: | :---: | :---: | :---: | :---: |
| pre-layout | 1.000 GHz | 1000 ps | **0 (PASS)** | 0 | 0.752 |
| pre-layout | 1.429 GHz | 700 ps | **0 (PASS)** | 0 | 1.054 |
| pre-layout | 1.667 GHz | 600 ps | **0 (PASS)** | 0 | 1.219 |
| pre-layout | 1.786 GHz | 560 ps | **0 (PASS)** | 0 | 1.301 |
| pre-layout | 1.923 GHz | 520 ps | **0 (PASS)** | 0 | 1.395 |
| pre-layout | 2.083 GHz | 480 ps | 2 | 0 | 1.503 |
| post-layout | 1.000 GHz | 1000 ps | **0 (PASS)** | 0 | 1.084 |
| post-layout | 1.111 GHz | 900 ps | **0 (PASS)** | 0 | 1.195 |
| post-layout | 1.250 GHz | 800 ps | **0 (PASS)** | 0 | 1.335 |
| post-layout | 1.282 GHz | 780 ps | **0 (PASS)** | 0 | 1.367 |
| post-layout | 1.299 GHz | 770 ps | **0 (PASS)** | 0 | 1.384 |
| post-layout | 1.316 GHz | 760 ps | **0 (PASS)** | 0 | 1.402 |
| post-layout | 1.333 GHz | 750 ps | **0 (PASS)** | 0 | 1.420 |
| post-layout | 1.351 GHz | 740 ps | 1 | 0 | 1.439 |
| post-layout | 1.389 GHz | 720 ps | 18 | 1 | 1.477 |


![waveform](layout/images/wave_post_1000ps.png)

![waveform](layout/images/wave_post_1000ps_ngspice.png)

![waveform](layout/images/wave_pre_1000ps.png)

![waveform](layout/images/wave_pre_1000ps_ngspice.png)

## 8. Speed and area optimisation history

### 8.1 Layout revisions

| Step | What changed | Top-cell core (lambda) | Effect |
| :--- | :--- | :---: | :--- |
| v1 | first working layout: 6 tracks everywhere, 2 staggered via levels per row, 5-lambda tracks, H = 134 | 522 x 512 = 267 k | DRC/LVS clean, but internal TSPC nodes carried 3.8-4.1 fF of wiring (2-3x their gate load): isolated TSPC clk-to-Q 114 ps -> 255 ps; post-layout design failed at 1 GHz (495/512 errors) |
| v2 | compact template (single via level, contacted pitch 9, tracks start at y = 31, 3-lambda tracks), per-row heights H = 62 + 9T | 558 x 413 = 230 k | cells 31-40 % shorter; post-layout 512/512 at 1.0 and 1.111 GHz with the original sizing |
| v2 + area pass | annealer area weight 2 -> 8, AOI321 re-searched to 6 tracks (3000 placement candidates) | 567 x 395 = 224 k | 512/512 at 1.111 GHz; ~91 % row utilisation |
| v3 (unweighted) | two-layer metal1/metal3 channel (AOI321 6 -> 4 tracks, PG/MUX 5 -> 3), metal4/metal5 block routing, per-row device heights + minimal grid padding, true cell widths (x-offset pin variants), one strap pair | 532 x 315 = 168 k (-25 %) | cell-internal C lower, but block-level C of the critical cone rose (32 fF) -> 2 failing vectors at 1.111 GHz |
| v3 | as above + critical-cone placement weight 16 (cone C 32 -> 21 fF, -34 %) | 537 x 315 = 169 k (-25 % vs v2, -37 % vs v1) | 512/512 up to 1.149 GHz (v2: 1.111 GHz); 1.176 GHz 2 err, 1.25 GHz 3 err (v2: 9); S3/S2 critical delays 20-25 ps faster |
| **v3, revision 2 (final)** | netlist revision 2 (section 8.3) + placement sweep: 5 rows, annealer seed and area weight chosen from 100 placements | 465 x 397 = 185 k | **512/512 (counting order) up to 1.333 GHz** (v3: 1.149 GHz); Item-9 t_pd,max 517.6 -> 455.5 ps |

### 8.2 Transistor sizing experiments (netlist changes)

Pre-layout, upsizing the critical path never helped (the bigger gates only add load); post-layout,
where every driver also sees wiring capacitance, it does.  Every variant below was laid out,
DRC/LVS-checked and extracted with the same flow.

| Variant | Change (all copies of the subcircuit) | Post-layout worst critical transition (explore) | Post-layout brute force |
| :--- | :--- | :---: | :--- |
| original | as designed | 1154 ps | 1.111 GHz pass; 1.176 GHz 3 err; 1.25 GHz 27 err |
| V1 | `TSPC_DFF_IN` output inverter 0.54/0.36 -> 1.08/0.54 um, MN5/MN6 0.36 -> 0.54 um | 1102 ps | - |
| V2 | V1 + `PG_JOINT_11T` transmission gates 0.36 -> 0.72 um, G pass/pull 0.54 -> 0.90/0.72 um, input inverters 0.36 -> 0.54 um | 1057 ps | - |
| **V3 (adopted for revision 1)** | V2 + `CARRY_STAGE_AOI321` output inverter (drives C2) 1.08/0.54 -> 1.62/0.81 um | **1037 ps** | final layout: 1.111 GHz pass; 1.136 GHz 1 err; 1.176 GHz 2 err; 1.25 GHz 9 err |
| V4 | V3 with AOI321 PMOS 1.98 -> 1.44 um | (pre-layout already worse) | - |
| V5 | V3 + `MUX21_TG` 0.54 -> 0.72 um | 1037 ps | no gain -> rejected |

**Pre- vs post-layout trade-off of the adopted sizing.**  With the original sizes the
pre-layout netlist passes 512/512 up to 1.818 GHz; with the adopted V3 sizes it passes up to
1.667 GHz (2 errors at 1.818 GHz) because the larger buffers add gate load that only pays off
once real wiring capacitance is present.  Post-layout - the silicon-relevant number - V3 is
faster at every frequency tested above the limit (1.25 GHz: 9 vs 27 failing vectors,
1.176 GHz: 2 vs 3) and keeps the verified 1.111 GHz limit.

The V3 sizes were the basis of revision 1; the original netlists
are kept (exactly reconstructed) in `layout/sim/variants/ORIG/`.

### 8.3 Revision 2 (2026-11-15): registers, C2 stage, output stage, placement

A node-by-node arrival-time trace of the v3 layout on its slowest transitions showed where the cycle is spent: input-register clock-to-Q 225-290 ps in the circuit (isolated: 189 ps), pass-gate P/G cell 80-280 ps, AOI321 (C2_B) 200-270 ps, the C2 inverter 100-150 ps (slow C2_B edge), and 120-170 ps from C2/C3 to S2/S3.  Revision 2 keeps the architecture and the single clock and changes only transistor sizes, the order of the series NMOS in the AOI321, one added inverter and the placement.  Every candidate was laid out, DRC/LVS-checked and extracted with the normal flow and screened on (a) the Item-9 delay of the extracted `CLA_4BIT` and (b) the settling time (launch clock edge to the last VDD/2 crossing of any core output) of the ten slowest counting-order transitions.  Re-running one netlist with different annealer seeds moves both numbers by about +-10 ps, so smaller differences were not treated as significant.

| Step (cumulative) | Change | Item-9 t_pd,max | Slowest counting-order settle | Decision |
| :--- | :--- | :---: | :---: | :--- |
| v3 | - | 517.6 ps | 964 ps | baseline (512/512 at 870 ps) |
| RR | `TSPC_DFF_IN`: MN1-MN4 0.36 -> 0.90, MP3 0.72 -> 1.44, MN5/MN6 0.54 -> 0.72, MN_INV 0.54 -> 0.72 um; `TSPC_DFF_OUT`: MN1-MN4 0.36 -> 0.90, MP3 0.45 -> 1.08, MN5/MN6 0.36 -> 0.72 um (chosen from 35 register layouts) | 517.6 ps | 863 ps | kept: isolated clock-to-Q (Q falling) 188.8 -> 140.0 ps, hold 58.2 -> 43.7 ps (input), 54.7 -> 38.5 ps (output) |
| N1 | + AOI321 pull-down re-ordered: C_in transistor at the output, P1 at the rail | 499.3 ps | 862 ps | kept |
| I4 | + C2 inverter 1.62/0.81 -> 1.08/0.54 um (2.16/0.99: 535 ps; 1.26/0.63: 494 ps; 0.90/0.45: no further gain) | 476.4 ps | 834 ps | kept: the inverter gate loads the slow C2_B node |
| C1 | + `XINV_S2`: S2 multiplexer input from a restoring inverter instead of the pass-gate P2 net | 466.9 ps | 850-871 ps (6 seeds) | kept |
| T1 | + `TSPC_DFF_IN` output inverter 1.08/0.72 -> 1.62/0.90 um | 463-478 ps (5 seeds) | 835-855 ps | kept; brute force: 830 ps pass, 800 ps 1 error |
| U1 | + `XOR2_OPT` pass gates 0.36 -> 0.72 (P) / 0.54 (N) um, MP_INVA 0.72 um | 455.9 ps | 823-843 ps | **final netlist** |
| placement | 5 rows, annealer seed and area weight from a sweep of 100 top-cell placements; `CLA_4BIT` seed from 16 | 455.5 ps | 820 ps | **final layout**: 512/512 at 750 ps |

Tried and rejected (laid out and measured the same way): multiplexers 0.36 um or P 0.72 / N 0.36 um (Item 9 542 / 557 ps on the v3 base) and 0.72 um (no gain); S3 XOR with the late carry C3 on the pass input instead of the gate input (Item 9 584 ps); C2_B select lines buffered by a second inverter (574 ps: the multiplexers need both polarities, and the buffered one arrives an inverter delay later); AOI321 PMOS 2.52 or 3.06 um (495 / 509 ps) and AOI321 2.52 / 1.26 um (no gain beyond the seed noise, larger cell); wider P/G transmission gates or B-inverter (no gain); input-register output inverter 2.16/1.08 um (no gain); output register with weaker X1 or X2 evaluation stacks (errors at 760 ps).

| Post-layout result | v3 (before) | **revision 2 (final)** | Change |
| :--- | :---: | :---: | :---: |
| t_pd,max (Item 9) | 517.6 ps | **455.5 ps** | -12.0 % |
| f_max formula (Item 10) | 1.737 GHz | **2.007 GHz** | +15.6 % |
| Highest error-free clock, 512 vectors in counting order | 1.149 GHz (870 ps) | **1.333 GHz (750 ps)** | +16.0 % |
| `TSPC_DFF_IN` clock-to-Q (worst) | 188.8 ps | 145.5 ps | -22.9 % |
| Hold time (worst register) | 58.2 ps | 42.8 ps | -26.4 % |
| P_avg at 1.0 GHz | 0.843 mW | 1.084 mW | +28.6 % |
| PDP at the verified clock | 498.4 fJ | 646.6 fJ | +29.7 % |
| Layout area | 49.86 x 28.35 um = 1414 um^2 | 43.38 x 35.73 um = 1550 um^2 | +9.6 % |
| Transistors / total gate width | 276 / 155.16 um | 278 / 212.94 um | |

**Area.**  Speed had priority over area in this revision.  The area grows because the nine input registers are 99 instead of 81 lambda wide (MP3 and the output-inverter PMOS are each folded into two fingers), one inverter cell is added, and every row now contains 10-lambda NMOS devices.  The placement sweep recovers part of it: the default placement of the same netlist (4 rows) is 597 x 323 lambda = 1562 um^2, the chosen one is 482 x 397 lambda = 1550 um^2 and was also the fastest of the six smallest placements that were simulated.  The cell widths are fixed by the number of gate columns, so further area reduction would mean giving up the folded register devices (about 16 ps of clock-to-Q).

**Power.**  The larger register and output devices and the higher clock-node capacitance raise the power at a given clock (table above); the PDP at the verified clock rises because the verified clock itself is higher.

**Remaining speed limiter.**  The first failing clock in counting order is 740 ps (1 of 512 vectors).  The vectors that fail first are 5 + 15 + 1 -> 6 + 0 + 0 (operand B falls 1111 -> 0000 and C_in falls: every P/G signal and then C2 change, and a late glitch on S3 is captured) and, about 20 ps further down, the carry ripple C_in 0 -> 1 with A + B = 7 (S3 has to rise through C2, the C3 multiplexer and the XOR).  The chain is still input-register clock-to-Q, the pass-gate P/G cell, the three-series AOI321 with its heavily loaded C2_B output, the C2 inverter and a multiplexer (plus an XOR for S3); the C2_B node alone carries about 6 fF of in-cell wiring.  Further gains need an architectural change (static P/G gates, a two-level C2, or carry-select of S3), not more sizing.

## 9. Generated files

| Path | Content |
| :--- | :--- |
| `layout/mag_v3/*.mag` | **final** magic layouts: 13 leaf cells, their row/x-offset variants (`<CELL>__T..x..`), 4 blocks, top `CLA_ADDER_4BIT.mag` |
| `layout/mag_v3/*_pex.spice`, `*_lvs.spice` | extracted netlists (with / without parasitics) for every cell and block |
| `layout/mag_v3/*.json` | per-cell/block data: size, pins, Euler sequences, track assignment, DRC/LVS result |
| `layout/images/*.png` | layout images (this report) and waveforms |
| `layout/sim/` | simulation results: brute-force sweeps (`sweep_*.json`), Item-9 timing (`timing_*.json`), Items 4/9/10/11 metrics (`metrics.json`, `final_metrics.json`) |
| `layout/sim/variants/ORIG/` | original (pre-revision) netlists |

