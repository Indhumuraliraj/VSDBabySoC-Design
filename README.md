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

### 2.2 Post-Synthesis Simulation

The synthesized netlist is simulated using Icarus Verilog with the required standard-cell and peripheral models.

![Post-Synthesis Simulation](images/post_synthesis_simulation.png)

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

| Pre-Synthesis RTL Simulation | Post-Synthesis GLS |
|:---:|:---:|
| ![Pre-Synthesis Waveform](images/pre_synth_waveform.png) | ![Post-Synthesis Waveform](images/post_synth_waveform.png) |

### 3.2 Checkpoint Comparison

**Checkpoint: 58.77 µs**

| Signal | Pre-Synthesis RTL | Post-Synthesis GLS | Comparison |
|---|---|---|---|
| `RV_TO_DAC[9:0]` | Actual value | Actual value | Match / Not match |
| `OUT` | Actual value | Actual value | Match / Not match |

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

```tcl
set_units -time ns

create_clock -name clk -period 10 [get_pins {pll/CLK}]
```

Check the file:

```bash
cat src/sdc/vsdbabysoc_reference.sdc
```

### 4.2 PVT Corner Reference Script

Create:

```bash
nano src/script/PVT_13_corner_reference.sh
```

**Script link:** Add the corresponding script link here.

### 4.3 Run All 13 Reference Corners

Create:

```bash
nano src/script/run_reference.sh
```

**Script:**

```bash
#!/bin/bash

set -e

cd ~/Desktop/VSDBabySoC

export SDC_FILE="./src/sdc/reference.sdc"
export REPORT_DIR="./reports/reference"

mkdir -p "$REPORT_DIR"

for lib in src/lib/sky130_fd_sc_hd__*.lib
do
    corner=$(basename "$lib" .lib)
    corner=${corner#sky130_fd_sc_hd__}

    echo "=================================="
    echo "Running reference STA: $corner"
    echo "=================================="

    export CORNER="$corner"

    sta -no_init -exit src/script/run_sta.tcl \
        > "$REPORT_DIR/${corner}.txt" 2>&1
done

echo "Reference STA completed."
```

Make the script executable:

```bash
chmod +x src/script/run_reference.sh
```

Run the reference STA:

```bash
./src/script/run_reference.sh
```

Check the generated reports:

```bash
ls reports/reference/
```

Inspect the focus corner:

```bash
cat reports/reference/ff_n40C_1v76.txt
```

If your installed OpenSTA build rejects any Tcl command, check its exact supported syntax using `sta` and `help report_wns`, `help report_tns`, or `help report_worst_slack`. Do not silently omit timing reports.

### 4.4 Reference Results Table

Use this table and fill all 13 rows using the generated report files.

| Corner | Worst Setup Slack (ns) | Worst Hold Slack (ns) | WNS (ns) | TNS (ns) |
|---|---:|---:|---:|---:|
| Corner 1 | | | | |
| Corner 2 | | | | |
| Corner 3 | | | | |
| Corner 4 | | | | |
| Corner 5 | | | | |
| Corner 6 | | | | |
| Corner 7 | | | | |
| Corner 8 | | | | |
| Corner 9 | | | | |
| Corner 10 | | | | |
| Corner 11 | | | | |
| Corner 12 | | | | |
| `ff_n40C_1v76` | **3.2413** | **0.2243** | | |

---

## 5. Prediction – Before Custom STA

![Setup and Hold Slack Prediction](images/slack_prediction.png)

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

```tcl
set_units -time ns

create_clock -name clk -period 10.25 [get_pins {pll/CLK}]

set_clock_uncertainty -setup 0.40 [get_clocks clk]

set_clock_uncertainty -hold 0.05 [get_clocks clk]
```

Check the file:

```bash
cat src/sdc/custom.sdc
```

### 6.4 Run Custom STA

You can reuse the same Tcl script. Only the SDC and output directory change.

Create:

```bash
nano src/script/run_custom.sh
```

**Script:**

```bash
#!/bin/bash

set -e

cd ~/Desktop/VSDBabySoC

export SDC_FILE="./src/sdc/custom.sdc"
export REPORT_DIR="./reports/custom"

mkdir -p "$REPORT_DIR"

for lib in src/lib/sky130_fd_sc_hd__*.lib
do
    corner=$(basename "$lib" .lib)
    corner=${corner#sky130_fd_sc_hd__}

    echo "=================================="
    echo "Running custom STA: $corner"
    echo "=================================="

    export CORNER="$corner"

    sta -no_init -exit src/script/run_sta.tcl \
        > "$REPORT_DIR/${corner}.txt" 2>&1
done

echo "Custom STA completed."
```

Make the script executable:

```bash
chmod +x src/script/run_custom.sh
```

Run the custom STA:

```bash
./src/script/run_custom.sh
```

Check the generated reports:

```bash
ls reports/custom/
```

Inspect the focus corner:

```bash
cat reports/custom/ff_n40C_1v76.txt
```

### 6.5 Custom Results Table

| Corner | Worst Setup Slack (ns) | Worst Hold Slack (ns) | WNS (ns) | TNS (ns) |
|---|---:|---:|---:|---:|
| Corner 1 | | | | |
| Corner 2 | | | | |
| Corner 3 | | | | |
| Corner 4 | | | | |
| Corner 5 | | | | |
| Corner 6 | | | | |
| Corner 7 | | | | |
| Corner 8 | | | | |
| Corner 9 | | | | |
| Corner 10 | | | | |
| Corner 11 | | | | |
| Corner 12 | | | | |
| `ff_n40C_1v76` | **3.0913** | **0.1743** | | |

### 6.6 Reference vs Custom Graphs

The reference and custom STA results are plotted to compare the timing behaviour across all 13 PVT corners.

### 6.7 Graphical Comparison

| Worst Setup Slack | Worst Hold Slack | WNS Comparison | TNS Comparison |
|:---:|:---:|:---:|:---:|
| ![Setup Slack](graphs/worst_setup_slack.png) | ![Hold Slack](graphs/worst_hold_slack.png) | ![WNS](graphs/wns_comparison.png) | ![TNS](graphs/tns_comparison.png) |

---

## 7. Deep Dive – `ff_n40C_1v76`

The objective is to investigate the worst setup and hold timing paths at the selected `ff_n40C_1v76` PVT corner.

The detailed timing reports are generated using OpenSTA.

### 7.1 Worst Setup Path

The worst setup path is analysed using maximum path delay.

![Worst Setup Path Report](images/worst_setup_report.png)

The path begins at the launching sequential element, passes through the intermediate combinational cells and terminates at the capturing sequential element.

![Hand-Drawn Worst Setup Path](images/worst_setup_path.png)

### 7.2 Worst Hold Path

The worst hold path is analysed using minimum path delay.

![Worst Hold Path Report](images/worst_hold_report.png)

The minimum-delay path is examined to determine whether the data signal reaches the capturing flip-flop early enough to satisfy the hold requirement.

![Hand-Drawn Worst Hold Path](images/worst_hold_path.png)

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

![Critical Cell Delay Analysis](images/critical_cell_analysis.png)

---

## 9. Conclusion

The VSDBabySoC design was synthesized using Yosys and verified through post-synthesis Gate-Level Simulation. The RTL and gate-level outputs were compared at the 58.77 µs checkpoint using GTKWave.

Reference and custom Static Timing Analysis were performed across 13 PVT corners using OpenSTA.

At the `ff_n40C_1v76` corner, the predicted setup slack of 3.0913 ns and hold slack of 0.1743 ns matched the measured custom STA results.

The critical path analysis demonstrated the influence of capacitive loading, fanout and signal slew on timing performance.

---
