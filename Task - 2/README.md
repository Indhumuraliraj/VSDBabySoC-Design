# VSDBabySoC – Gate-Level Simulation and Multi-Corner Static Timing Analysis (OpenSTA)

## Given Requirement

| My unique parameters | Value |
|---|---|
| Clock period on `pll/CLK` | **10.25 ns** |
| Clock uncertainty | setup **0.40 ns**, hold **0.05 ns** |
| Focus corner | **`ff_n40C_1v76`** |
| GLS checkpoint time | **58.77 µs** |
| Synthesis library | `sky130_fd_sc_hd__tt_025C_1v80.lib` |

---

## Table of Contents

1. [Objective](#1-objective)
2. [Hand-Drawn Block Diagram of the Flow](#2-hand-drawn-block-diagram-of-the-gls--sta-flow)
3. [Step 1 – Synthesis and Gate-Level Simulation](#3-step-1--synthesis-and-gate-level-simulation)
4. [Step 2 – Reference STA (13 corners, 10 ns)](#4-step-2--reference-sta-13-corners-10-ns)
5. [Step 3 – Hand Prediction](#5-step-3--prediction-before-custom-sta)
6. [Step 4 – Custom STA and Graphs](#6-step-4--custom-sta-and-graphs)
7. [Step 5 – Deep Dive at `ff_n40C_1v76`](#7-step-5--deep-dive-at-ff_n40c_1v76)
8. [Step 6 – Largest-Delay Cell](#8-step-6--largest-delay-cell-on-the-worst-setup-path)
9. [Step 7 – Why Does One Flip-Flop Drive 512 Loads?](#9-step-7--why-does-one-flip-flop-drive-512-loads)
10. [Conclusion](#10-conclusion)
11. [References](#11-references)

---

## 1. Objective

Perform Gate-Level Simulation (GLS) and Multi-Corner Static Timing Analysis (STA) on the VSDBabySoC design:

1. Synthesize VSDBabySoC with Yosys using the `tt_025C_1v80` library.
2. Run post-synthesis GLS and compare it with the pre-synthesis RTL simulation at **58.77 µs**.
3. Run reference STA over all **13 PVT corners** with a 10 ns clock.
4. **Predict by hand** the setup/hold slack at `ff_n40C_1v76` for the custom constraints.
5. Run custom STA (10.25 ns clock, 0.40 ns setup / 0.05 ns hold uncertainty) over all 13 corners.
6. Investigate the worst setup and hold paths at `ff_n40C_1v76`.
7. Identify the single largest-delay cell on the worst setup path and explain why it is slow.
8. Explain why a flip-flop on that path has a fanout of 512.

---

## 2. Hand-Drawn Block Diagram of the GLS + STA Flow

> Hand-drawn on paper (no software-made diagram).

![Hand-drawn GLS + STA flow](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/hand_drawn_flow.jpeg)

---

## 3. Step 1 – Synthesis and Gate-Level Simulation

### 3.1 Synthesis with Yosys

**Step 1 – create the output directory**

```bash
mkdir -p output/post_synth_sim
```

**Step 2 – Yosys script:** [post_synth.ys](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/src/script/post_synth.ys)

**Step 3 – run**

```bash
yosys -s src/script/post_synth.ys -l output/post_synth_sim/post_synth.log
```

**Step 4 – check the result**

```bash
ls -lh output/post_synth_sim/
```

```
output/post_synth_sim/
├── vsdbabysoc.synth.v    --> gate-level netlist
└── post_synth.log        --> synthesis log
```

### 3.2 Post-synthesis simulation (Icarus Verilog)

**Compile** (`-DFUNCTIONAL` + `UNIT_DELAY=#1` give every gate a 1 ns delay):

```bash
iverilog -g2012 -DFUNCTIONAL '-DUNIT_DELAY=#1' \
  -I src/include -I src/module \
  -o output/post_synth_sim/post_synth_sim.out \
  src/module/testbench.v \
  output/post_synth_sim/vsdbabysoc.synth.v \
  src/module/avsdpll.v \
  src/module/avsddac.v \
  src/gls_model/primitives.v \
  $HOME/.ciel/sky130A/libs.ref/sky130_fd_sc_hd/verilog/sky130_fd_sc_hd.v
```

**Run**

```bash
cd output/post_synth_sim
./post_synth_sim.out
```

**Open the waveform in GTKWave**

```bash
gtkwave post_synth_sim.vcd
```

![Post-synthesis simulation](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/post_synth_sim.png)

### 3.3 Compare pre-synthesis RTL vs post-synthesis GLS at 58.77 µs

Both VCDs are opened in GTKWave and the cursor is placed at **58.77 µs**.

| Pre-Synthesis RTL | Post-Synthesis GLS |
|:---:|:---:|
| ![Pre-synthesis waveform](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/pre_synth_58.77.png) | ![Post-synthesis waveform](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/post_synth_58.77.png) |

**Checkpoint: 58.77 µs**

| Signal | Pre-Synthesis RTL | Post-Synthesis GLS | Result |
|---|---|---|---|
| `RV_TO_DAC[9:0]` | 36 | 36 | ✅ Match |
| `OUT` | 0.03519 | 0.03519 | ✅ Match |

The synthesized netlist preserves the RTL behaviour at the checkpoint.

### 3.4 Start-up difference between RTL and GLS (X values and reset)

At the start of simulation, `RV_TO_DAC` is **X (unknown)** in both runs. The first time the whole 10-bit bus becomes defined is:

| Parameter | RTL (pre-synthesis) | GLS (post-synthesis) |
|---|---|---|
| Initial state of `RV_TO_DAC` | X | X |
| First defined value | 0 | 0 |
| **First defined time** | **0.1625 µs** | **0.1635 µs** |

**Explanation.** `RV_TO_DAC` first becomes fully defined at **0.1625 µs in the RTL run** and at **0.1635 µs in the GLS run**, so GLS takes **1 ns longer**. The causes are:

- **Registers start as X.** Neither the RTL registers nor the synthesized flip-flops have an initial value. The design only reaches a known state once reset is applied and the clock from the PLL model starts toggling.
- **Reset has to propagate.** The output stays X until `reset` has been applied and a clock edge has captured the reset value into the registers that feed `RV_TO_DAC`.
- **GLS adds gate delay.** The RTL evaluates behaviourally with zero delay, while the gate-level netlist is simulated with the cell models using `UNIT_DELAY=#1` (1 ns per gate). The reset value therefore reaches the output about 1 ns later, which matches the measured 1 ns offset.
- **Flip-flop models start as X.** The sky130 flip-flop models begin in an unknown state, so X is removed only after reset and the first valid clock edge.

After this start-up window the two runs agree, as shown at 58.77 µs.

**Verification done in GTKWave:** the top-level `RV_TO_DAC[9:0]` bus was selected, all 10 bits are defined at the recorded timestamp, and the time is the first X → valid transition.

| RTL: first defined at 0.1625 µs | GLS: first defined at 0.1635 µs |
|:---:|:---:|
| ![RTL start-up](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/rtl_startup_0.1625us.png) | ![GLS start-up](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/gls_startup_0.1635us.png) |

---

## 4. Step 2 – Reference STA (13 corners, 10 ns)

Only `create_clock -period 10` on `pll/CLK`. No uncertainty and no I/O delays.

### 4.1 Reference SDC – `src/sdc/vsdbabysoc_reference.sdc`

![Reference SDC](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/sdc_reference.png)

### 4.2 STA script for all 13 corners – `src/script/PVT_13_corner_reference.sh`

Script: [PVT_13_corner_reference.sh](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/src/script/PVT_13_corner_reference.sh)

### 4.3 Run

```bash
chmod +x src/script/PVT_13_corner_reference.sh
./src/script/PVT_13_corner_reference.sh
```

![Reference STA output](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/pvt_output_reference.png)

### 4.4 Reference results (10 ns, no uncertainty)

| Corner | Worst Setup Slack (ns) | Worst Hold Slack (ns) | WNS (ns) | TNS (ns) |
|---|---:|---:|---:|---:|
| tt_025C_1v80 | 1.2603 | 0.3096 | 0.0000 | 0.0000 |
| ff_100C_1v65 | 3.1853 | 0.2491 | 0.0000 | 0.0000 |
| ff_100C_1v95 | 4.6274 | 0.1960 | 0.0000 | 0.0000 |
| ff_n40C_1v56 | 0.8047 | 0.2915 | 0.0000 | 0.0000 |
| ff_n40C_1v65 | 2.1788 | 0.2551 | 0.0000 | 0.0000 |
| **ff_n40C_1v76** | **3.2413** | **0.2243** | 0.0000 | 0.0000 |
| ss_100C_1v40 | -12.5117 | 0.9053 | -12.5117 | -10390.8184 |
| ss_100C_1v60 | -5.8042 | 0.6420 | -5.8042 | -4376.8208 |
| ss_n40C_1v28 | -57.1574 | 1.8296 | -57.1574 | -50329.1875 |
| ss_n40C_1v35 | -36.1855 | 1.3475 | -36.1855 | -31467.5098 |
| ss_n40C_1v40 | -28.0853 | 1.1249 | -28.0853 | -23873.4785 |
| ss_n40C_1v44 | -23.7070 | 0.9909 | -23.7070 | -19861.8887 |
| ss_n40C_1v76 | -6.2654 | 0.5038 | -6.2654 | -4368.2661 |

Fast corners meet setup; every slow (`ss`) corner violates setup at 10 ns. Hold is met everywhere.

---

## 5. Step 3 – Prediction (before custom STA)

Done **by hand, on paper, before running Step 4**.

**Setup and hold slack prediction**

![Hand-drawn setup/hold slack prediction](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/prediction_setup_hold%20slack.jpeg)

**Setup slack vs corner graph (expected shape)**

![Hand-drawn expected setup-slack-vs-corner graph](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/graph.jpeg)

### Expected graph shape (setup slack vs corner)

- The `ff` corners are positive, and the lowest-voltage `ff_n40C_1v56` is the smallest of them.
- The `ss` corners are negative. The lowest voltage, `ss_n40C_1v28`, is the worst (about −57 ns), and slack improves as voltage rises towards `ss_n40C_1v76`.
- The custom curve has the same shape as the reference, shifted down by a constant 0.15 ns.

---

## 6. Step 4 – Custom STA and Graphs

### 6.1 Custom SDC – `src/sdc/vsdbabysoc_custom.sdc`

![Custom SDC](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/sdc_custom.png)

### 6.2 STA script for all 13 corners – `src/script/PVT_13_corner_custom.sh`

Script: [PVT_13_corner_custom.sh](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/src/script/PVT_13_corner_custom.sh)

### 6.3 Run

```bash
chmod +x src/script/PVT_13_corner_custom.sh
./src/script/PVT_13_corner_custom.sh
```

![Custom STA output](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/pvt_output_custom.png)

### 6.4 Custom results (10.25 ns, setup 0.40 ns, hold 0.05 ns)

| Corner | Worst Setup Slack (ns) | Worst Hold Slack (ns) | WNS (ns) | TNS (ns) |
|---|---:|---:|---:|---:|
| tt_025C_1v80 | 1.1103 | 0.2596 | 0.0000 | 0.0000 |
| ff_100C_1v65 | 3.0353 | 0.1991 | 0.0000 | 0.0000 |
| ff_100C_1v95 | 4.4774 | 0.1460 | 0.0000 | 0.0000 |
| ff_n40C_1v56 | 0.6547 | 0.2415 | 0.0000 | 0.0000 |
| ff_n40C_1v65 | 2.0288 | 0.2051 | 0.0000 | 0.0000 |
| **ff_n40C_1v76** | **3.0913** | **0.1743** | 0.0000 | 0.0000 |
| ss_100C_1v40 | -12.6617 | 0.8553 | -12.6617 | -10537.0010 |
| ss_100C_1v60 | -5.9542 | 0.5920 | -5.9542 | -4521.5708 |
| ss_n40C_1v28 | -57.3074 | 1.7796 | -57.3074 | -50480.2344 |
| ss_n40C_1v35 | -36.3355 | 1.2975 | -36.3355 | -31618.2598 |
| ss_n40C_1v40 | -28.2353 | 1.0749 | -28.2353 | -24024.0781 |
| ss_n40C_1v44 | -23.8570 | 0.9409 | -23.8570 | -20012.1895 |
| ss_n40C_1v76 | -6.4154 | 0.4538 | -6.4154 | -4512.7661 |

The SDC was applied exactly: setup slack moved by **−0.15 ns** (+0.25 ns period, −0.40 ns uncertainty) and hold slack by **−0.05 ns** at every corner.

### 6.5 Graphs (reference and custom on the same plot)

| Worst Setup Slack | Worst Hold Slack |
|:---:|:---:|
| ![Setup slack](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/setup%20slack.png) | ![Hold slack](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/hold%20slack.png) |
| **WNS** | **TNS** |
| ![WNS](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/wns.png) | ![TNS](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/tns.png) |

---

## 7. Step 5 – Deep Dive at `ff_n40C_1v76`

Reports were generated with:

```tcl
report_checks -path_delay max -fields {slew cap input_pins fanout} -digits 4
report_checks -path_delay min -fields {slew cap input_pins fanout} -digits 4
```

### 7.1 Worst setup path (`-path_delay max`)

![Worst setup path report](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/setup%20path.png)

The path starts at a launching flip-flop whose output drives a fanout of **512**, passes through the combinational cells and ends at the capturing sequential element.

**Hand-drawn worst setup path** (startpoint, cells, endpoint, delays marked):

![Hand-drawn worst setup path](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/worst%20setup%20path.jpeg)

### 7.2 Worst hold path (`-path_delay min`)

![Worst hold path report](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/hold%20path.png)

The minimum-delay path is checked to see whether data reaches the capturing flip-flop late enough to satisfy hold: hold slack = **+0.1743 ns**, so hold is met.

**Hand-drawn worst hold path:**

![Hand-drawn worst hold path](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/worst%20hold%20path.jpeg)

---

## 8. Step 6 – Largest-Delay Cell on the Worst Setup Path

From `report_checks -fields {slew cap fanout}` at `ff_n40C_1v76`:

| Item | Value |
|---|---|
| **Cell (largest delay)** | `sky130_fd_sc_hd__dfxtp_1` – the launching reset flip-flop (the path startpoint) |
| **Fanout** | **512** |
| Output capacitance | `___ pF` |
| Input slew | `___ ns` |
| Output slew | ≈ **10 ns** |
| Cell delay | `___ ns` |

![Critical cell delay analysis](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/largest%20delay.jpeg)

### Why is it slow: its type, its load, or its input slew?

The largest-delay cell on the worst setup path is the launching reset flip-flop, `sky130_fd_sc_hd__dfxtp_1`, which drives a fanout of 512 with an output slew of about 10 ns. Its delay comes from **the load**, not from its type or its input slew.

---

## 9. Step 7 – Why Does One Flip-Flop Drive 512 Loads?

**Because every register-file entry in RVMYTH needs a reset.**

- RVMYTH has a register file of **32 registers × 32 bits = 1024 bits**.
- Every bit needs a reset, as in `rvmyth.v`: `CPU_Xreg_value_a3[xreg] = CPU_reset_a3 ? xreg : ...`
- All of these bits share **one reset signal (`CPU_reset_a3`)**. A single flip-flop output therefore has to reach hundreds of register bits. About **512** loads sit on this net, split by reset polarity.
- The synthesis flow here **does not insert buffers**, so a minimum-size `dfxtp_1` drives all of them directly, which gives the large delay and slew.

**Impact**

- Setup is still met only because this is a **fast corner**.
- The ≈10 ns slew is far above the ≈1.5 ns `max_transition` limit, so this is a **design-rule (max slew) violation**.
- At a slow corner this path would probably fail.

**Fixes**

- Insert a **buffer tree** (for example `repair_design` with a max-fanout limit).
- **Upsize or replicate** the reset flip-flop.
- **Distribute the reset per register row** in the RTL.

---

## 10. Conclusion

- **Prediction vs result:** the hand prediction at `ff_n40C_1v76` was setup = 3.0913 ns and hold = 0.1743 ns. OpenSTA gave exactly **3.0913 ns and 0.1743 ns**.
- **Why they agree:** slack is linear in the clock period and uncertainty. The data-path and clock-network delays are the same in both runs, so only the constraint values change: setup shifts by (+0.25 − 0.40) = −0.15 ns and hold by −0.05 ns. Any difference would come only from a change in the paths themselves, which the SDC edit does not cause.
- **PVT trend:** `ff` corners pass and `ss` corners fail setup at both clock settings. The slowest corner, `ss_n40C_1v28`, is the worst (≈ −57 ns).
- **Critical path:** at `ff_n40C_1v76`, the largest delay comes from a `dfxtp_1` reset flip-flop with fanout 512, a load-driven delay caused by the shared register-file reset with no buffering.
- **GLS:** the RTL and gate-level outputs match at 58.77 µs. The 1 ns difference in start-up (0.1625 µs vs 0.1635 µs) comes from X initialisation, reset propagation and the unit gate delay in GLS.

---

## 11. References

- OpenSTA: <https://github.com/The-OpenROAD-Project/OpenSTA>
- Day 19 multi-corner STA script reference: <https://github.com/arunkpv/vsd-hdp/blob/main/docs/Day_19.md>
# VSDBabySoC – Gate-Level Simulation and Multi-Corner Static Timing Analysis (OpenSTA)

## Given Requirement

| My unique parameters | Value |
|---|---|
| Clock period on `pll/CLK` | **10.25 ns** |
| Clock uncertainty | setup **0.40 ns**, hold **0.05 ns** |
| Focus corner | **`ff_n40C_1v76`** |
| GLS checkpoint time | **58.77 µs** |
| Synthesis library | `sky130_fd_sc_hd__tt_025C_1v80.lib` |

---

## Table of Contents

1. [Objective](#1-objective)
2. [Hand-Drawn Block Diagram of the Flow](#2-hand-drawn-block-diagram-of-the-gls--sta-flow)
3. [Step 1 – Synthesis and Gate-Level Simulation](#3-step-1--synthesis-and-gate-level-simulation)
4. [Step 2 – Reference STA (13 corners, 10 ns)](#4-step-2--reference-sta-13-corners-10-ns)
5. [Step 3 – Hand Prediction](#5-step-3--prediction-before-custom-sta)
6. [Step 4 – Custom STA and Graphs](#6-step-4--custom-sta-and-graphs)
7. [Step 5 – Deep Dive at `ff_n40C_1v76`](#7-step-5--deep-dive-at-ff_n40c_1v76)
8. [Step 6 – Largest-Delay Cell](#8-step-6--largest-delay-cell-on-the-worst-setup-path)
9. [Step 7 – Why Does One Flip-Flop Drive 512 Loads?](#9-step-7--why-does-one-flip-flop-drive-512-loads)
10. [Conclusion](#10-conclusion)
11. [References](#11-references)

---

## 1. Objective

Perform Gate-Level Simulation (GLS) and Multi-Corner Static Timing Analysis (STA) on the VSDBabySoC design:

1. Synthesize VSDBabySoC with Yosys using the `tt_025C_1v80` library.
2. Run post-synthesis GLS and compare it with the pre-synthesis RTL simulation at **58.77 µs**.
3. Run reference STA over all **13 PVT corners** with a 10 ns clock.
4. **Predict by hand** the setup/hold slack at `ff_n40C_1v76` for the custom constraints.
5. Run custom STA (10.25 ns clock, 0.40 ns setup / 0.05 ns hold uncertainty) over all 13 corners.
6. Investigate the worst setup and hold paths at `ff_n40C_1v76`.
7. Identify the single largest-delay cell on the worst setup path and explain why it is slow.
8. Explain why a flip-flop on that path has a fanout of 512.

---

## 2. Hand-Drawn Block Diagram of the GLS + STA Flow

> Hand-drawn on paper (no software-made diagram).

![Hand-drawn GLS + STA flow](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/hand_drawn_flow.jpeg)

---

## 3. Step 1 – Synthesis and Gate-Level Simulation

### 3.1 Synthesis with Yosys

**Step 1 – create the output directory**

```bash
mkdir -p output/post_synth_sim
```

**Step 2 – Yosys script:** [post_synth.ys](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/src/script/post_synth.ys)

**Step 3 – run**

```bash
yosys -s src/script/post_synth.ys -l output/post_synth_sim/post_synth.log
```

**Step 4 – check the result**

```bash
ls -lh output/post_synth_sim/
```

```
output/post_synth_sim/
├── vsdbabysoc.synth.v    --> gate-level netlist
└── post_synth.log        --> synthesis log
```

### 3.2 Post-synthesis simulation (Icarus Verilog)

**Compile** (`-DFUNCTIONAL` + `UNIT_DELAY=#1` give every gate a 1 ns delay):

```bash
iverilog -g2012 -DFUNCTIONAL '-DUNIT_DELAY=#1' \
  -I src/include -I src/module \
  -o output/post_synth_sim/post_synth_sim.out \
  src/module/testbench.v \
  output/post_synth_sim/vsdbabysoc.synth.v \
  src/module/avsdpll.v \
  src/module/avsddac.v \
  src/gls_model/primitives.v \
  $HOME/.ciel/sky130A/libs.ref/sky130_fd_sc_hd/verilog/sky130_fd_sc_hd.v
```

**Run**

```bash
cd output/post_synth_sim
./post_synth_sim.out
```

**Open the waveform in GTKWave**

```bash
gtkwave post_synth_sim.vcd
```

![Post-synthesis simulation](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/post_synth_sim.png)

### 3.3 Compare pre-synthesis RTL vs post-synthesis GLS at 58.77 µs

Both VCDs are opened in GTKWave and the cursor is placed at **58.77 µs**.

| Pre-Synthesis RTL | Post-Synthesis GLS |
|:---:|:---:|
| ![Pre-synthesis waveform](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/pre_synth_58.77.png) | ![Post-synthesis waveform](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/post_synth_58.77.png) |

**Checkpoint: 58.77 µs**

| Signal | Pre-Synthesis RTL | Post-Synthesis GLS | Result |
|---|---|---|---|
| `RV_TO_DAC[9:0]` | 36 | 36 | ✅ Match |
| `OUT` | 0.03519 | 0.03519 | ✅ Match |

The synthesized netlist preserves the RTL behaviour at the checkpoint.

### 3.4 Start-up difference between RTL and GLS (X values and reset)

At the start of simulation, `RV_TO_DAC` is **X (unknown)** in both runs. The first time the whole 10-bit bus becomes defined is:

| Parameter | RTL (pre-synthesis) | GLS (post-synthesis) |
|---|---|---|
| Initial state of `RV_TO_DAC` | X | X |
| First defined value | 0 | 0 |
| **First defined time** | **0.1625 µs** | **0.1635 µs** |

**Explanation.** `RV_TO_DAC` first becomes fully defined at **0.1625 µs in the RTL run** and at **0.1635 µs in the GLS run**, so GLS takes **1 ns longer**. The causes are:

- **Registers start as X.** Neither the RTL registers nor the synthesized flip-flops have an initial value. The design only reaches a known state once reset is applied and the clock from the PLL model starts toggling.
- **Reset has to propagate.** The output stays X until `reset` has been applied and a clock edge has captured the reset value into the registers that feed `RV_TO_DAC`.
- **GLS adds gate delay.** The RTL evaluates behaviourally with zero delay, while the gate-level netlist is simulated with the cell models using `UNIT_DELAY=#1` (1 ns per gate). The reset value therefore reaches the output about 1 ns later, which matches the measured 1 ns offset.
- **Flip-flop models start as X.** The sky130 flip-flop models begin in an unknown state, so X is removed only after reset and the first valid clock edge.

After this start-up window the two runs agree, as shown at 58.77 µs.

**Verification done in GTKWave:** the top-level `RV_TO_DAC[9:0]` bus was selected, all 10 bits are defined at the recorded timestamp, and the time is the first X → valid transition.

| RTL: first defined at 0.1625 µs | GLS: first defined at 0.1635 µs |
|:---:|:---:|
| ![RTL start-up](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/rtl_startup_0.1625us.png) | ![GLS start-up](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/gls_startup_0.1635us.png) |

---

## 4. Step 2 – Reference STA (13 corners, 10 ns)

Only `create_clock -period 10` on `pll/CLK`. No uncertainty and no I/O delays.

### 4.1 Reference SDC – `src/sdc/vsdbabysoc_reference.sdc`

![Reference SDC](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/sdc_reference.png)

### 4.2 STA script for all 13 corners – `src/script/PVT_13_corner_reference.sh`

Script: [PVT_13_corner_reference.sh](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/src/script/PVT_13_corner_reference.sh)

### 4.3 Run

```bash
chmod +x src/script/PVT_13_corner_reference.sh
./src/script/PVT_13_corner_reference.sh
```

![Reference STA output](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/pvt_output_reference.png)

### 4.4 Reference results (10 ns, no uncertainty)

| Corner | Worst Setup Slack (ns) | Worst Hold Slack (ns) | WNS (ns) | TNS (ns) |
|---|---:|---:|---:|---:|
| tt_025C_1v80 | 1.2603 | 0.3096 | 0.0000 | 0.0000 |
| ff_100C_1v65 | 3.1853 | 0.2491 | 0.0000 | 0.0000 |
| ff_100C_1v95 | 4.6274 | 0.1960 | 0.0000 | 0.0000 |
| ff_n40C_1v56 | 0.8047 | 0.2915 | 0.0000 | 0.0000 |
| ff_n40C_1v65 | 2.1788 | 0.2551 | 0.0000 | 0.0000 |
| **ff_n40C_1v76** | **3.2413** | **0.2243** | 0.0000 | 0.0000 |
| ss_100C_1v40 | -12.5117 | 0.9053 | -12.5117 | -10390.8184 |
| ss_100C_1v60 | -5.8042 | 0.6420 | -5.8042 | -4376.8208 |
| ss_n40C_1v28 | -57.1574 | 1.8296 | -57.1574 | -50329.1875 |
| ss_n40C_1v35 | -36.1855 | 1.3475 | -36.1855 | -31467.5098 |
| ss_n40C_1v40 | -28.0853 | 1.1249 | -28.0853 | -23873.4785 |
| ss_n40C_1v44 | -23.7070 | 0.9909 | -23.7070 | -19861.8887 |
| ss_n40C_1v76 | -6.2654 | 0.5038 | -6.2654 | -4368.2661 |

Fast corners meet setup; every slow (`ss`) corner violates setup at 10 ns. Hold is met everywhere.

---

## 5. Step 3 – Prediction (before custom STA)

Done **by hand, on paper, before running Step 4**.

**Setup and hold slack prediction**

![Hand-drawn setup/hold slack prediction](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/prediction_setup_hold%20slack.jpeg)

**Setup slack vs corner graph (expected shape)**

![Hand-drawn expected setup-slack-vs-corner graph](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/graph.jpeg)

### Expected graph shape (setup slack vs corner)

- The `ff` corners are positive, and the lowest-voltage `ff_n40C_1v56` is the smallest of them.
- The `ss` corners are negative. The lowest voltage, `ss_n40C_1v28`, is the worst (about −57 ns), and slack improves as voltage rises towards `ss_n40C_1v76`.
- The custom curve has the same shape as the reference, shifted down by a constant 0.15 ns.

---

## 6. Step 4 – Custom STA and Graphs

### 6.1 Custom SDC – `src/sdc/vsdbabysoc_custom.sdc`

![Custom SDC](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/sdc_custom.png)

### 6.2 STA script for all 13 corners – `src/script/PVT_13_corner_custom.sh`

Script: [PVT_13_corner_custom.sh](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/src/script/PVT_13_corner_custom.sh)

### 6.3 Run

```bash
chmod +x src/script/PVT_13_corner_custom.sh
./src/script/PVT_13_corner_custom.sh
```

![Custom STA output](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/pvt_output_custom.png)

### 6.4 Custom results (10.25 ns, setup 0.40 ns, hold 0.05 ns)

| Corner | Worst Setup Slack (ns) | Worst Hold Slack (ns) | WNS (ns) | TNS (ns) |
|---|---:|---:|---:|---:|
| tt_025C_1v80 | 1.1103 | 0.2596 | 0.0000 | 0.0000 |
| ff_100C_1v65 | 3.0353 | 0.1991 | 0.0000 | 0.0000 |
| ff_100C_1v95 | 4.4774 | 0.1460 | 0.0000 | 0.0000 |
| ff_n40C_1v56 | 0.6547 | 0.2415 | 0.0000 | 0.0000 |
| ff_n40C_1v65 | 2.0288 | 0.2051 | 0.0000 | 0.0000 |
| **ff_n40C_1v76** | **3.0913** | **0.1743** | 0.0000 | 0.0000 |
| ss_100C_1v40 | -12.6617 | 0.8553 | -12.6617 | -10537.0010 |
| ss_100C_1v60 | -5.9542 | 0.5920 | -5.9542 | -4521.5708 |
| ss_n40C_1v28 | -57.3074 | 1.7796 | -57.3074 | -50480.2344 |
| ss_n40C_1v35 | -36.3355 | 1.2975 | -36.3355 | -31618.2598 |
| ss_n40C_1v40 | -28.2353 | 1.0749 | -28.2353 | -24024.0781 |
| ss_n40C_1v44 | -23.8570 | 0.9409 | -23.8570 | -20012.1895 |
| ss_n40C_1v76 | -6.4154 | 0.4538 | -6.4154 | -4512.7661 |

The SDC was applied exactly: setup slack moved by **−0.15 ns** (+0.25 ns period, −0.40 ns uncertainty) and hold slack by **−0.05 ns** at every corner.

### 6.5 Graphs (reference and custom on the same plot)

| Worst Setup Slack | Worst Hold Slack |
|:---:|:---:|
| ![Setup slack](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/setup%20slack.png) | ![Hold slack](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/hold%20slack.png) |
| **WNS** | **TNS** |
| ![WNS](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/wns.png) | ![TNS](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/tns.png) |

---

## 7. Step 5 – Deep Dive at `ff_n40C_1v76`

Reports were generated with:

```tcl
report_checks -path_delay max -fields {slew cap input_pins fanout} -digits 4
report_checks -path_delay min -fields {slew cap input_pins fanout} -digits 4
```

### 7.1 Worst setup path (`-path_delay max`)

![Worst setup path report](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/setup%20path.png)

The path starts at a launching flip-flop whose output drives a fanout of **512**, passes through the combinational cells and ends at the capturing sequential element.

**Hand-drawn worst setup path** (startpoint, cells, endpoint, delays marked):

![Hand-drawn worst setup path](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/worst%20setup%20path.jpeg)

### 7.2 Worst hold path (`-path_delay min`)

![Worst hold path report](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/hold%20path.png)

The minimum-delay path is checked to see whether data reaches the capturing flip-flop late enough to satisfy hold: hold slack = **+0.1743 ns**, so hold is met.

**Hand-drawn worst hold path:**

![Hand-drawn worst hold path](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/worst%20hold%20path.jpeg)

---

## 8. Step 6 – Largest-Delay Cell on the Worst Setup Path

From `report_checks -fields {slew cap fanout}` at `ff_n40C_1v76`:

| Item | Value |
|---|---|
| **Cell (largest delay)** | `sky130_fd_sc_hd__dfxtp_1` – the launching reset flip-flop (the path startpoint) |
| **Fanout** | **512** |
| Output capacitance | `___ pF` |
| Input slew | `___ ns` |
| Output slew | ≈ **10 ns** |
| Cell delay | `___ ns` |

![Critical cell delay analysis](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/largest%20delay.jpeg)

### Why is it slow: its type, its load, or its input slew?

The largest-delay cell on the worst setup path is the launching reset flip-flop, `sky130_fd_sc_hd__dfxtp_1`, which drives a fanout of 512 with an output slew of about 10 ns. Its delay comes from **the load**, not from its type or its input slew.

---

## 9. Step 7 – Why Does One Flip-Flop Drive 512 Loads?

**Because every register-file entry in RVMYTH needs a reset.**

- RVMYTH has a register file of **32 registers × 32 bits = 1024 bits**.
- Every bit needs a reset, as in `rvmyth.v`: `CPU_Xreg_value_a3[xreg] = CPU_reset_a3 ? xreg : ...`
- All of these bits share **one reset signal (`CPU_reset_a3`)**. A single flip-flop output therefore has to reach hundreds of register bits. About **512** loads sit on this net, split by reset polarity.
- The synthesis flow here **does not insert buffers**, so a minimum-size `dfxtp_1` drives all of them directly, which gives the large delay and slew.

**Impact**

- Setup is still met only because this is a **fast corner**.
- The ≈10 ns slew is far above the ≈1.5 ns `max_transition` limit, so this is a **design-rule (max slew) violation**.
- At a slow corner this path would probably fail.

**Fixes**

- Insert a **buffer tree** (for example `repair_design` with a max-fanout limit).
- **Upsize or replicate** the reset flip-flop.
- **Distribute the reset per register row** in the RTL.

---

## 10. Conclusion

- **Prediction vs result:** the hand prediction at `ff_n40C_1v76` was setup = 3.0913 ns and hold = 0.1743 ns. OpenSTA gave exactly **3.0913 ns and 0.1743 ns**.
- **Why they agree:** slack is linear in the clock period and uncertainty. The data-path and clock-network delays are the same in both runs, so only the constraint values change: setup shifts by (+0.25 − 0.40) = −0.15 ns and hold by −0.05 ns. Any difference would come only from a change in the paths themselves, which the SDC edit does not cause.
- **PVT trend:** `ff` corners pass and `ss` corners fail setup at both clock settings. The slowest corner, `ss_n40C_1v28`, is the worst (≈ −57 ns).
- **Critical path:** at `ff_n40C_1v76`, the largest delay comes from a `dfxtp_1` reset flip-flop with fanout 512, a load-driven delay caused by the shared register-file reset with no buffering.
- **GLS:** the RTL and gate-level outputs match at 58.77 µs. The 1 ns difference in start-up (0.1625 µs vs 0.1635 µs) comes from X initialisation, reset propagation and the unit gate delay in GLS.

---

## 11. References

- OpenSTA: <https://github.com/The-OpenROAD-Project/OpenSTA>
- Day 19 multi-corner STA script reference: <https://github.com/arunkpv/vsd-hdp/blob/main/docs/Day_19.md>
- open_pdks (source of the sky130 Liberty files, not stored in this repo): <https://github.com/RTimothyEdwards/open_pdks>
- skywater-pdk-libs-sky130_fd_sc_hd: <https://github.com/google/skywater-pdk-libs-sky130_fd_sc_hd>
