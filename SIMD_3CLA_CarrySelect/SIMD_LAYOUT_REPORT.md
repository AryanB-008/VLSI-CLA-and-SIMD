# 8-Bit SIMD Adder: Physical Layout, Extraction & Post-Layout Verification

Companion of [`simd_design_summary.md`](simd_design_summary.md). All layouts open directly in magic: `cd layout/mag && magic -T ../../../SCN6M_DEEP.09.tech27 SIMD_ADDER_8BIT`.

## 1. Summary

| Cell | Size (λ) | Size (µm) | Area (µm²) | FETs | DRC | LVS | Routed nets | Top-level wire (λ) |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `SIMD_CORE_8BIT` | 1070 × 322 | 96.30 × 28.98 | 2791 | 440 | 0 | OK | 23 | 9495 |
| `SIMD_ADDER_8BIT` | 1070 × 549 | 96.30 × 49.41 | 4758 | 748 | 0 | OK | 29 | 11754 |
| `BASELINE_CORE_8BIT` | 710 × 246 | 63.90 × 22.14 | 1415 | 248 | 0 | OK | 1 | 540 |
| `BASELINE_ADDER_8BIT` | 854 × 472 | 76.86 × 42.48 | 3265 | 534 | 0 | OK | 27 | 9855 |
| `CARRY_GATE` | 36 × 71 | 3.24 × 6.39 | 20.7 | 2 | 0 | OK | — | — |
| `SEL_DRV` | 45 × 80 | 4.05 × 7.20 | 29.2 | 6 | 0 | OK | — | — |
| `SEL_MUX` | 90 × 89 | 8.10 × 8.01 | 64.9 | 12 | 0 | OK | — | — |

The three `CLA_4BIT` macros are the Part-I layout, byte-identical (`md5sum -c layout/mag/FROZEN_CLA_4BIT.md5`); the TSPC registers are row variants of the Part-I register cells (same transistors and Euler ordering; ports re-chosen for the row grid, exactly as Part-I places them).

## 2. Methodology

### 2.1 Hierarchy

```
SIMD_ADDER_8BIT            output-register row | SIMD_CORE_8BIT macro | 2 input-register rows
 └ SIMD_CORE_8BIT          1 row (SEL_DRV, 5 x SEL_MUX, CARRY_GATE) | macro band CLA1_0 | CLA1_1 | CLA0
    └ CLA_4BIT  (x3)       frozen Part-I block: 17 leaf cells in 3 rows + its own metal4/metal5 routing
       └ leaf cells        frozen Part-I Euler-path cells
```

The Part-I blocks contain leaf cells only, so the top level was assembled as bands of macros and cell rows, using the same router and LVS check as Part I:

* **Bands.** A floorplan is a stack of bands: macro bands (blocks side by side at fixed x, never modified) and standard-cell rows (order optimised by simulated annealing on weighted wirelength, macro pins as fixed terminals; the C4 / select nets carry 8–16× weight).
* **Power by abutment.** Every macro has known edge rails (CLA_4BIT: VSS bottom, VDD top). Rows adjacent to a macro are oriented so that the shared rail carries the same net; full-width metal1 rails are painted along every band edge and joined to one metal2 strap pair on the left edge, so macros that do not sit on the strap column are still powered (this fixed a floating-VDD LVS error in the first build).
* **Over-the-macro routing.** The top level routes on the same 9λ metal4 (horizontal) / metal5 (vertical) grid as Part-I. Each macro is placed on the grid; its metal4/metal5 geometry is read back from the .mag hierarchy and every grid node it occupies is blocked, except the nodes of its *port* nets, which become terminal groups that the router may join anywhere (a PathFinder router with terminal groups). Free tracks over the CLAs are used.
* **Stacked contact on macro pins.** The CLA_4BIT port `S2` is enclosed on metal4 by the block's own `C2_B` / `C4_1` wiring, so it can only be reached from metal5 directly above. A metal5 via over a leaf cell's pin contact is a DRC error across the hierarchy ("can't overlap those layers"); a stacked `m345contact` drawn **exactly coincident** with the leaf's metal3→metal4 contact is legal (verified with magic). The router uses it for every macro pin it enters from metal5.
* **Off-centre contacts.** In an x-mirrored CLA instance the leaf contacts sit 1λ off the grid centre, so a via on the neighbouring node would be 3λ away (metal4 spacing 4λ); such nodes are excluded from vias. The final floorplans use unmirrored macros.
* **Constant inputs.** `CLA1_0.Cin = 0` is tied with a metal2→metal3→metal4 stack on the VSS strap.
* **Checks.** magic DRC (full hierarchy), extraction (`ext2spice lvs`, then `cthresh 0` for all capacitances), and the Part-I hash-based LVS of the flattened extracted netlist against the flattened schematic (folded fingers merged).

### 2.2 Leaf cells

The three new cells use the Part-I leaf-cell style (Euler trails by exhaustive DFS, P/N gate alignment, two-layer metal1/metal3 channel, metal4 pins). Each was checked DRC/LVS standalone and as every row variant used.

#### CARRY_GATE

36 × 71 λ, 1 channel track(s), 2 FETs, DRC 0, LVS OK. Euler P: `CIN1-MP_G-VDD`; N: `CIN1-MN_G-VSS`.

![CARRY_GATE](layout/images/CARRY_GATE.png)

Stick diagram: ![CARRY_GATE stick](stick_diagrams/png/CARRY_GATE.png)

#### SEL_DRV

45 × 80 λ, 2 channel track(s), 6 FETs, DRC 0, LVS OK. Euler P: `SEL_B-MP_B-VDD-MP_S_f0-SEL-MP_S_f1-VDD-MP_X-XB`; N: `SEL_B-MN_B-VSS-MN_S-SEL / VSS-MN_X-XB`.

![SEL_DRV](layout/images/SEL_DRV.png)

Stick diagram: ![SEL_DRV stick](stick_diagrams/png/SEL_DRV.png)

#### SEL_MUX

90 × 89 λ, 3 channel track(s), 12 FETs, DRC 0, LVS OK. Euler P: `D0_B-MPI0-VDD-MPR0_f0-D0_R-MPR0_f1-VDD-MPR1_f0-D1_R-MP1-Y-MP0-D0_R / D1_B-MPI1-VDD-MPR1_f1-D1_R`; N: `D0_B-MNI0-VSS-MNR0-D0_R-MN0-Y-MN1-D1_R-MNR1-VSS-MNI1-D1_B`.

![SEL_MUX](layout/images/SEL_MUX.png)

Stick diagram: ![SEL_MUX stick](stick_diagrams/png/SEL_MUX.png)

## 3. Floor plans and pitches (Item 7 equivalent)

### SIMD_CORE_8BIT

| Band | Kind | Rails (e = VSS bottom) | y (λ) | Height (λ) | Contents (left → right) |
| --- | :---: | :---: | :---: | :---: | :---: |
| 0 | row | o | 0 | 84 | XGATE, XMUX5, XMUXC, XMUX6, XMUX7, XMUX4, XSEL |
| 1 | macro | — | 76 | 246 | XCLA1_0, XCLA1_1, XCLA0 |

![SIMD_CORE_8BIT](layout/images/SIMD_CORE_8BIT.png)

Top-level routing only (metal1 rails, metal4, metal5): ![SIMD_CORE_8BIT routing](layout/images/SIMD_CORE_8BIT_routing.png)

Stick / floor-plan diagram: ![SIMD_CORE_8BIT stick](stick_diagrams/png/SIMD_CORE_8BIT.png)

### SIMD_ADDER_8BIT

| Band | Kind | Rails (e = VSS bottom) | y (λ) | Height (λ) | Contents (left → right) |
| --- | :---: | :---: | :---: | :---: | :---: |
| 0 | row | e | 0 | 85 | XRCL, XRS5, XRCO, XRS6, XRS7, XRS2, XRS4, XRS0, XRS1, XRS3 |
| 1 | macro | — | 77 | 322 | XCORE |
| 2 | row | o | 391 | 85 | XRB7, XRA5, XRA4, XRA6, XRB3, XRB0, XRA1, XRB2, XRC, XRA2 |
| 3 | row | e | 468 | 81 | XRM, XRA7, XRB5, XRB4, XRB6, XRA3, XRA0, XRB1 |

![SIMD_ADDER_8BIT](layout/images/SIMD_ADDER_8BIT.png)

Top-level routing only (metal1 rails, metal4, metal5): ![SIMD_ADDER_8BIT routing](layout/images/SIMD_ADDER_8BIT_routing.png)

Stick / floor-plan diagram: ![SIMD_ADDER_8BIT stick](stick_diagrams/png/SIMD_ADDER_8BIT.png)

### BASELINE_CORE_8BIT

| Band | Kind | Rails (e = VSS bottom) | y (λ) | Height (λ) | Contents (left → right) |
| --- | :---: | :---: | :---: | :---: | :---: |
| 0 | macro | — | 0 | 246 | XCLA0, XCLA1 |

![BASELINE_CORE_8BIT](layout/images/BASELINE_CORE_8BIT.png)

Top-level routing only (metal1 rails, metal4, metal5): ![BASELINE_CORE_8BIT routing](layout/images/BASELINE_CORE_8BIT_routing.png)

Stick / floor-plan diagram: ![BASELINE_CORE_8BIT stick](stick_diagrams/png/BASELINE_CORE_8BIT.png)

### BASELINE_ADDER_8BIT

| Band | Kind | Rails (e = VSS bottom) | y (λ) | Height (λ) | Contents (left → right) |
| --- | :---: | :---: | :---: | :---: | :---: |
| 0 | row | o | 0 | 84 | XRS3, XRS1, XRS2, XRS0, XRS7, XRS5, XRCO, XRS6, XRS4 |
| 1 | macro | — | 76 | 246 | XCORE |
| 2 | row | o | 314 | 85 | XRB1, XRA1, XRC, XRA2, XRB2, XRB4, XRA4, XRB5 |
| 3 | row | e | 391 | 81 | XRA3, XRB3, XRA0, XRB0, XRA7, XRB7, XRA5, XRA6, XRB6 |

![BASELINE_ADDER_8BIT](layout/images/BASELINE_ADDER_8BIT.png)

Top-level routing only (metal1 rails, metal4, metal5): ![BASELINE_ADDER_8BIT routing](layout/images/BASELINE_ADDER_8BIT_routing.png)

Stick / floor-plan diagram: ![BASELINE_ADDER_8BIT stick](stick_diagrams/png/BASELINE_ADDER_8BIT.png)

**Pitches.** Routing grid 9λ (0.81 µm) in x and y for metal4/metal5; macro pitch 360λ (CLA_4BIT core 333λ + straps 17λ + 10λ spacing); register rows 89–90λ high, rows overlap by the 8λ rail; select row 85λ; CLA band 246λ; cell widths are true widths (DFF_IN 99λ, DFF_OUT 81λ, SEL_MUX 90λ, SEL_DRV 45λ, CARRY_GATE 36λ).

## 4. Post-layout extraction

Top-level wiring capacitance of `SIMD_CORE_8BIT` (only the nets drawn at this level; the CLA-internal wiring is extracted inside each macro): total 58.6 fF.

| Net | Role | C (fF) |
| --- | :---: | :---: |
| C4 | CLA0 carry → SEL_DRV input | 2.92 |
| Cout_lo | SEL net (5 mux selects + Cout_lo output) | 3.51 |
| SEL_B | complement select | 4.03 |
| CIN1 | carry-gate output → CLA1_1 Cin | 3.27 |
| H0_S4 | CLA1_0 S0 → mux | 3.52 |
| H1_S4 | CLA1_1 S0 → mux | 2.45 |
| H0_S7 | CLA1_0 S3 → mux | 2.39 |
| H1_S7 | CLA1_1 S3 → mux | 1.67 |
| H0_C8 | CLA1_0 Cout → mux | 1.58 |
| H1_C8 | CLA1_1 Cout → mux | 3.92 |
| a4 | operand into both upper copies | 2.62 |
| b4 | operand into both upper copies | 2.80 |
| a7 | operand into both upper copies | 3.60 |

The sizing study assumed 2 fF (C4) and 4 fF (SEL, SEL_B).

## 5. Schematic vs post-layout

| Quantity | Schematic | Post-layout | Change |
| --- | :---: | :---: | :---: |
| SIMD core, Item 4a, MODE 0 (t_pd, ps) | 426.9 | 717.3 | +68 % |
| SIMD core, Item 4a, MODE 1 (t_pd, ps) | 373.4 | 630.7 | +69 % |
| Baseline core, Item 4a (t_pd, ps) | 659.0 | 1032.4 | +57 % |
| SIMD core, search, MODE 0 (t_pd, ps) | 730.5 | 1242.5 | +70 % |
| SIMD core, search, MODE 1 (t_pd, ps) | 634.5 | 1060.5 | +67 % |
| Baseline core, search (t_pd, ps) | 917.5 | 1438.5 | +57 % |
| SIMD_ADDER_8BIT: verified clock (GHz) | 1.429 | 0.909 | -36 % |
| BASELINE_ADDER_8BIT: verified clock (GHz) | 1.250 | 0.755 | -40 % |
| TSPC_DFF_IN clock-to-Q (ps), Part-I | 121.2 | 145.5 |  |
| TSPC hold time (ps), Part-I | 37.2 | 42.8 |  |

## 6. Verification results

See `simd_design_summary.md` §5 for the vector sets and the full sweep tables; raw data in `layout/sim/brute8.json`.

**SIMD_ADDER_8BIT, pre:**

| T (ps) | f (GHz) | lo | hi | lo1 | hi1 | total errors | P_avg (mW) |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 900 | 1.111 | 0/512 | 0/512 | 0/512 | 0/512 | 0/2048 | 1.755 |
| 800 | 1.250 | 0/512 | 0/512 | 0/512 | 0/512 | 0/2048 | 1.962 |
| 750 | 1.333 | 0/512 | 0/512 | 0/512 | 0/512 | 0/2048 | 2.087 |
| 700 | 1.429 | 0/512 | 0/512 | 0/512 | 0/512 | 0/2048 | 2.230 |
| 650 | 1.538 | 0/512 | 0/512 | 0/512 | 2/512 | 2/2048 | 2.395 |

**BASELINE_ADDER_8BIT, pre:**

| T (ps) | f (GHz) | lo | hi | lo1 | hi1 | total errors | P_avg (mW) |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 1100 | 0.909 | 0/512 | 0/512 | — | — | 0/1024 | 1.295 |
| 1000 | 1.000 | 0/512 | 0/512 | — | — | 0/1024 | 1.416 |
| 950 | 1.053 | 0/512 | 0/512 | — | — | 0/1024 | 1.487 |
| 900 | 1.111 | 0/512 | 0/512 | — | — | 0/1024 | 1.565 |
| 850 | 1.176 | 0/512 | 0/512 | — | — | 0/1024 | 1.650 |
| 800 | 1.250 | 0/512 | 0/512 | — | — | 0/1024 | 1.748 |
| 750 | 1.333 | 5/512 | 16/512 | — | — | 21/1024 | 1.859 |

**SIMD_ADDER_8BIT, post:**

| T (ps) | f (GHz) | lo | hi | lo1 | hi1 | total errors | P_avg (mW) |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 1200 | 0.833 | 0/512 | 0/512 | 0/512 | 0/512 | 0/2048 | 1.925 |
| 1100 | 0.909 | 0/512 | 0/512 | 0/512 | 0/512 | 0/2048 | 2.088 |
| 1075 | 0.930 | 0/512 | 8/512 | 0/512 | 8/512 | 16/2048 | 2.136 |
| 1050 | 0.952 | 0/512 | 8/512 | 0/512 | 8/512 | 16/2048 | 2.182 |

**BASELINE_ADDER_8BIT, post:**

| T (ps) | f (GHz) | lo | hi | lo1 | hi1 | total errors | P_avg (mW) |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 1500 | 0.667 | 0/512 | 0/512 | — | — | 0/1024 | 1.380 |
| 1400 | 0.714 | 0/512 | 0/512 | — | — | 0/1024 | 1.470 |
| 1350 | 0.741 | 0/512 | 0/512 | — | — | 0/1024 | 1.520 |
| 1325 | 0.755 | 0/512 | 0/512 | — | — | 0/1024 | 1.546 |
| 1300 | 0.769 | 0/512 | 16/512 | — | — | 16/1024 | 1.574 |

## 7. Simulation notes

Simulation note: no `.options savecurrents` in any deck — in ngspice that option stores every device current (about 45 MB per simulated ns for these extracted netlists); without it each run needs ~25 MB. Clocked runs use a 2 ps maximum step (crossings within 1.5 ps of a 1 ps step).
