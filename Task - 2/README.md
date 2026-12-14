# VSDBabySoC – Gate-Level Simulation and Multi-Corner Static Timing Analysis Using OpenSTA

## 1. Objective

The objective of this project is to perform Gate-Level Simulation (GLS) and Multi-Corner Static Timing Analysis (STA) on the VSDBabySoC design using Yosys, Icarus Verilog, GTKWave and OpenSTA.

The project is divided into the following stages:

1. Synthesize the VSDBabySoC RTL design using Yosys with the `tt_025C_1v80` standard-cell library.
2. Perform post-synthesis Gate-Level Simulation and compare its output with the pre-synthesis RTL simulation.
3. Perform reference Static Timing Analysis across all 13 PVT corners using a 10 ns clock period.
4. Predict setup and hold slack at the `ff_n40C_1v76` corner using the custom timing constraints.
5. Perform custom multi-corner STA using a 10.25 ns clock period, 0.40 ns setup uncertainty and 0.05 ns hold uncertainty.
6. Investigate the worst setup and hold timing paths at `ff_n40C_1v76`.
7. Identify the cell contributing the largest delay on the worst setup path and analyse its slew, capacitance and fanout.

The final objective is to compare analytical predictions with actual OpenSTA results and understand how clock constraints and PVT variations affect the timing behaviour of the design.

---

## 2. Post-Synthesis Gate-Level Simulation (GLS)

The post-synthesis Gate-Level Simulation verifies the functionality of the synthesized VSDBabySoC netlist.

The RTL design is synthesized using Yosys with the `tt_025C_1v80` standard-cell library. The generated gate-level netlist is then simulated using Icarus Verilog.

The simulation waveform is opened in GTKWave to observe the internal and output signals.

### 2.1 Synthesis

Yosys reads the RTL source files, performs synthesis and generates a standard-cell-mapped Verilog netlist.

### 2.1.1 Synthesis Using Yosys

Yosys is used to synthesise the VSDBabySoC RTL design using the tt_025C_1v80 standard-cell library and generate the gate-level netlist.

Step 1: Create the output directory
```
mkdir -p output/post_synth_sim
```
Step 2: create & Execute the Yosys synthesis script

Create the synthesis script: [post_synth.ys](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/src/script/post_synth.ys)

Run:
```
yosys -s src/script/post_synth.ys
```
To save the synthesis log:
```
yosys -s src/script/post_synth.ys \
-l output/post_synth_sim/yosys_synthesis.log
```
Step 3: Check the generated gate-level netlist
```
ls -lh output/post_synth_sim/
```
Expected output:
```
output/post_synth_sim/
├── vsdbabysoc.synth.v
└── yosys_synthesis.log
```
The generated vsdbabysoc.synth.v netlist is used for post-synthesis Gate-Level Simulation.


### 2.2 Post-Synthesis Simulation

The synthesized netlist is simulated using Icarus Verilog with the required standard-cell and peripheral models.

Step 1: Create the output directory
```
mkdir -p output/post_synth_sim
```
Step 2: Compile the Gate-Level Simulation

Run the following Icarus Verilog command:
```
iverilog -g2012 -DFUNCTIONAL '-DUNIT_DELAY=#1' \
-I src/include \
-I src/module \
-o output/post_synth_sim/gls.out \
src/module/testbench.v \
output/post_synth_sim/vsdbabysoc.synth.v \
src/module/avsdpll.v \
src/module/avsddac.v \
src/gls_model/primitives.v \
~/.ciel/sky130A/libs.ref/sky130_fd_sc_hd/verilog/sky130_fd_sc_hd.v
```
Step 3: Run the simulation
```
cd output/post_synth_sim
./post_synth_sim.out
```

Step 4: Open the waveform in GTKWave
```
gtkwave output/post_synth_sim/post_synth_sim.vcd
```

![Post-Synthesis Simulation](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/post_synth_sim.png)

---

## 3. Compare Pre-Synthesis and Post-Synthesis Simulation

The purpose is to verify whether the synthesized gate-level design preserves the functional behaviour of the original RTL design.

The pre-synthesis and post-synthesis VCD files are opened in GTKWave and compared at the specified checkpoint time of **58.77 µs**.

At the beginning of simulation, some signals may contain unknown (`X`) values.

These differences occur because:

- RTL registers may not have assigned initial values.
- Gate-level flip-flops can start with unknown states.
- Reset must be applied before the design reaches a known state.
- Gate-level simulation models cell-level propagation behaviour.

After reset and initialisation, the signals are compared at the specified checkpoint.

### 3.1 Simulated Output

| Pre-Synthesis RTL Simulation | Post-Synthesis GLS  Simulation |
|:---:|:---:|
| ![Pre-Synthesis Waveform](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/pre_synth_58.77.png) | ![Post-Synthesis Waveform](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/post_synth_58.77.png) |

### 3.2 Checkpoint Comparison

**Checkpoint: 58.77 µs**

| Signal | Pre-Synthesis RTL | Post-Synthesis GLS | Comparison |
|---|---|---|---|
| `RV_TO_DAC[9:0]` | 36 | 36 | Match  |
| `OUT` | 0.03519 | 0.03519 | Match  |

### 3.3 Result

At the 58.77 µs checkpoint, the observed `RV_TO_DAC[9:0]` and `OUT` values are compared between the RTL and post-synthesis simulations.

Matching values confirm that the synthesized netlist preserves the expected functionality at the selected checkpoint.

---

## 4. Reference Static Timing Analysis (STA)

The reference STA establishes the baseline timing characteristics of the VSDBabySoC design across all 13 PVT corners.

A reference clock period of **10 ns** is applied to the `pll/CLK` pin.

No clock uncertainty or input/output delay constraints are applied in this stage.

### 4.1 Reference SDC File

The project uses the following directory:

```bash
src/sdc/
```

Create the SDC file:

```bash
nano src/sdc/vsdbabysoc_reference.sdc
```

**SDC contents:**

![image](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/sdc_reference.png)



### 4.2 PVT Corner Reference Script

Create:

```bash
nano src/script/PVT_13_corner_reference.sh
```

Create the Reference STA script: [PVT_13_corner_reference.sh](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/src/script/PVT_13_corner_reference.sh)

### 4.3 Run All 13 Reference Corners


Make the script executable:

```bash
chmod +x /script/PVT_13_corner_reference.sh
```

Run the reference STA:

```bash
./script/PVT_13_corner_reference.sh
```

output:
![image](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/pvt_output_reference.png)



### 4.4 Reference Results Table

Use this table and fill all 13 rows using the generated report files.

| Corner | Worst Setup Slack (ns) | Worst Hold Slack (ns) | WNS (ns) | TNS (ns) |
|---|---:|---:|---:|---:|
| tt_025C_1v80 | 1.2603 | 0.3096 | 0.0000 | 0.0000 |
| ff_100C_1v65 | 3.1853 | 0.2491 | 0.0000 | 0.0000 |
| ff_100C_1v95 | 4.6274 | 0.1960 | 0.0000 | 0.0000 |
| ff_n40C_1v56 | 0.8047 | 0.2915 | 0.0000 | 0.0000 |
| ff_n40C_1v65 | 2.1788 | 0.2551 | 0.0000 | 0.0000 |
| ff_n40C_1v76 | 3.2413 | 0.2243 | 0.0000 | 0.0000 |
| ss_100C_1v40 | -12.5117 | 0.9053 | -12.5117 | -10390.8184 |
| ss_100C_1v60 | -5.8042 | 0.6420 | -5.8042 | -4376.8208 |
| ss_n40C_1v28 | -57.1574 | 1.8296 | -57.1574 | -50329.1875 |
| ss_n40C_1v35 | -36.1855 | 1.3475 | -36.1855 | -31467.5098 |
| ss_n40C_1v40 | -28.0853 | 1.1249 | -28.0853 | -23873.4785 |
| ss_n40C_1v44 | -23.7070 | 0.9909 | -23.7070 | -19861.8887 |
| ss_n40C_1v76 | -6.2654 | 0.5038 | -6.2654 | -4368.2661 |

---

## 5. Prediction – Before Custom STA

![Setup and Hold Slack Prediction](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/prediction_setup_hold%20slack.jpeg)
![image](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/graph.jpeg)

---

## 6. Custom SDC – 13-Corner STA

The custom STA evaluates the timing behaviour of VSDBabySoC using the custom timing constraints across all 13 PVT corners.

The custom SDC modifies the reference clock period and introduces setup and hold uncertainty.

The results are compared with the reference STA to understand the effect of the modified timing constraints.

### 6.1 Custom Timing Constraints

- Clock period: **10.25 ns**
- Setup uncertainty: **0.40 ns**
- Hold uncertainty: **0.05 ns**
- Clock pin: `pll/CLK`

### 6.2 Analysis Parameters

For each of the 13 corners, the following parameters are recorded:

1. Worst setup slack.
2. Worst hold slack.
3. WNS.
4. TNS.

The results are stored separately from the reference reports to allow direct comparison.

### 6.3 Create Custom SDC

Create:

```bash
nano src/sdc/custom.sdc
```

**SDC contents:**
![image](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/sdc_custom.png)
Check the file:

```bash
cat src/sdc/vsdbabysoc_custom.sdc
```

### 6.4 Run Custom STA

You can reuse the same Tcl script. Only the SDC and output directory change.

Create:

```bash
nano script/PVT_13_corner_custom.sh
```

Create the custom STA script: [PVT_13_corner_custom.sh](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/src/script/PVT_13_corner_custom.sh)

Make the script executable:

```bash
chmod +x script/PVT_13_corner_custom.sh
```

Run the custom STA:

```bash
./script/PVT_13_corner_custom.sh
```

output:
![image](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/pvt_output_custom.png)

### 6.5 Custom Results Table

| Corner | Worst Setup Slack (ns) | Worst Hold Slack (ns) | WNS (ns) | TNS (ns) |
|---|---:|---:|---:|---:|
| tt_025C_1v80 | 1.1103 | 0.2596 | 0.0000 | 0.0000 |
| ff_100C_1v65 | 3.0353 | 0.1991 | 0.0000 | 0.0000 |
| ff_100C_1v95 | 4.4774 | 0.1460 | 0.0000 | 0.0000 |
| ff_n40C_1v56 | 0.6547 | 0.2415 | 0.0000 | 0.0000 |
| ff_n40C_1v65 | 2.0288 | 0.2051 | 0.0000 | 0.0000 |
| ff_n40C_1v76 | 3.0913 | 0.1743 | 0.0000 | 0.0000 |
| ss_100C_1v40 | -12.6617 | 0.8553 | -12.6617 | -10537.0010 |
| ss_100C_1v60 | -5.9542 | 0.5920 | -5.9542 | -4521.5708 |
| ss_n40C_1v28 | -57.3074 | 1.7796 | -57.3074 | -50480.2344 |
| ss_n40C_1v35 | -36.3355 | 1.2975 | -36.3355 | -31618.2598 |
| ss_n40C_1v40 | -28.2353 | 1.0749 | -28.2353 | -24024.0781 |
| ss_n40C_1v44 | -23.8570 | 0.9409 | -23.8570 | -20012.1895 |
| ss_n40C_1v76 | -6.4154 | 0.4538 | -6.4154 | -4512.7661 |

### 6.6 Reference vs Custom Graphs

The reference and custom STA results are plotted to compare the timing behaviour across all 13 PVT corners.

### 6.7 Graphical Comparison

| Worst Setup Slack | Worst Hold Slack | 
|:---:|:---:|
| ![Setup Slack](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/setup%20slack.png) | ![Hold Slack](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/hold%20slack.png) | 
| WNS Comparison | TNS Comparison |
| ![WNS](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/wns.png) | ![TNS](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/tns.png) |

---

## 7. Deep Dive – `ff_n40C_1v76`

The objective is to investigate the worst setup and hold timing paths at the selected `ff_n40C_1v76` PVT corner.

The detailed timing reports are generated using OpenSTA.

### 7.1 Worst Setup Path

The worst setup path is analysed using maximum path delay.

![Worst Setup Path Report](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/setup%20path.png)

The path begins at the launching sequential element, passes through the intermediate combinational cells and terminates at the capturing sequential element.

![Hand-Drawn Worst Setup Path](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/worst%20setup%20path.jpeg)

### 7.2 Worst Hold Path

The worst hold path is analysed using minimum path delay.

![Worst Hold Path Report](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/hold%20path.png)

The minimum-delay path is examined to determine whether the data signal reaches the capturing flip-flop early enough to satisfy the hold requirement.

![Hand-Drawn Worst Hold Path](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/worst%20hold%20path.jpeg)

---

## 8. Think and Analyse – Critical Cell Delay Identification

The worst setup path is examined to identify the single cell contributing the largest delay.

The following parameters are considered:

- Cell type
- Cell delay
- Input slew
- Output slew
- Capacitance
- Fanout

The cell's delay is analysed to understand whether it is mainly caused by its cell type, capacitive load or input slew.

![Critical Cell Delay Analysis](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%202/images/largest%20delay.jpeg)

---
Think further: why does the flip-flop drive 512 loads?

RVMYTH has a register file of 32 registers × 32 bits (1024 bits). Every bit needs a reset, as in CPU_Xreg_value_a3[xreg] = CPU_reset_a3 ? xreg : ... in rvmyth.v. All of these bits share one reset signal (CPU_reset_a3), so one flip-flop output has to reach hundreds of register bits (about 512 on this net, split by reset polarity). Synthesis does not insert buffers, so a minimum-size dfxtp_1 drives all the loads, which gives the large delay and slew.

Impact: setup is still met only because this is the fast corner. The 10 ns slew is far above the ~1.5 ns max_transition limit, so it is a design-rule violation, and the path would probably fail at a slow corner.

Fix: insert a buffer tree (repair_design with a max-fanout limit), upsize or replicate the reset flop, or distribute the reset per register row in the RTL.

## 9. Conclusion

The VSDBabySoC design was synthesized using Yosys and verified through post-synthesis Gate-Level Simulation. The RTL and gate-level outputs were compared at the 58.77 µs checkpoint using GTKWave.

Reference and custom Static Timing Analysis were performed across 13 PVT corners using OpenSTA.

At the `ff_n40C_1v76` corner, the predicted setup slack of 3.0913 ns and hold slack of 0.1743 ns matched the measured custom STA results.

The critical path analysis demonstrated the influence of capacitive loading, fanout and signal slew on timing performance.
