# TASK 19: Analytical vs Measured Waveform Period (VSDBabySoC)

**Topic:** Analysis | **Platform:** VSDBabySoC (PLL + RVMYTH RISC-V core + DAC) | **Tools:** Icarus Verilog, GTKWave

> **Result in one line:** the analytical steady-state period of **14.910 µs** (421 clocks × 35.416 ns) matches the GTKWave measurement of **14.910 µs** exactly, both zero-to-zero and peak-to-peak.

---

## Table of Contents

1. [Objective](#objective)
2. [VSDBabySoC Architecture (Hand-drawn Block Diagram)](#vsdbabysoc-architecture-hand-drawn-block-diagram)
3. [Step 1: Baseline Simulation](#step-1-baseline-simulation)
4. [Step 2: Task, Computing Clock Cycles from the Assembly](#step-2-task-computing-clock-cycles-from-the-assembly)
5. [Step 3: Prediction by Hand (Before Simulating)](#step-3-prediction-by-hand-before-simulating)
6. [Step 4: Think and Answer, BEQ Target and Pass 1 vs Pass 2](#step-4-think-and-answer-beq-target-and-pass-1-vs-pass-2)
7. [Step 5: Think Further, Peak-to-Peak Measurement](#step-5-think-further-peak-to-peak-measurement)
8. [Analytical vs Measured Comparison](#analytical-vs-measured-comparison)
9. [Corrections Made After Review](#corrections-made-after-review)
10. [Code and Files](#code-and-files)
11. [Conclusion](#conclusion)
12. [References](#references)

---

## Objective

Calculate, from the RISC-V assembly program alone, the number of clock cycles needed for one full rise-and-fall of the DAC output, convert it to time using the PLL clock period, and then verify it against the waveform measured in GTKWave.

The task covers:
- Understanding the VSDBabySoC architecture.
- Analysing the RISC-V assembly (initialization, rising loop, falling loop, final BEQ).
- Calculating loop iterations and branch penalties.
- Determining first-pass and steady-state (second-pass onward) clock cycles.
- Measuring the DAC input waveform in GTKWave, and explaining any gap between prediction and measurement.

---

## VSDBabySoC Architecture (Hand-drawn Block Diagram)

VSDBabySoC is a mixed-signal SoC made of three IP blocks:

| Block | Role |
|---|---|
| **PLL** | Takes the reference clock `REF` and generates the faster core clock `CLK` (multiplication factor 8). |
| **RVMYTH (RISC-V core)** | Executes the assembly program and produces the 10-bit digital value `RV_TO_DAC[9:0]`. |
| **DAC** | Converts `RV_TO_DAC[9:0]` into the analog output `OUT`. |

**Signal flow:** `REF → PLL → CLK → RISC-V Core → RV_TO_DAC[9:0] → DAC → OUT`

![VSDBabySoC Block Diagram](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/block%20diagram.jpeg?raw=true)

---

## Step 1: Baseline Simulation

**Goal:** run the VSDBabySoC pre-synthesis simulation and capture `REF`, `CLK`, `reset`, `RV_TO_DAC[9:0]` and `OUT`.

Pre-synthesis simulation checks the RTL Verilog before it is converted to a gate-level netlist. The design is simulated with Icarus Verilog and the VCD file is inspected in GTKWave.

### Inputs: commands

```bash
git clone https://github.com/manili/VSDBabySoC.git
cd VSDBabySoC

# Compile the testbench and RTL
iverilog -o output/pre_synth_sim/pre_synth_sim.out -DPRE_SYNTH_SIM \
    -I src/include -I src/module \
    src/module/testbench.v

# Run the simulation (generates pre_synth_sim.vcd)
cd output/pre_synth_sim
./pre_synth_sim.out

# Open the waveform
gtkwave pre_synth_sim.vcd
```

**Testbench stimulus:** `reset` is held high at the start of the simulation and released at about **120 ns**. After release, the RISC-V core starts executing the program.

### Outputs: GTKWave waveforms

Full simulation output:

![Simulation Output](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/ouput1.png?raw=true)

| **Rising loop: start** | **Peak** | **Falling loop: end** |
|:---:|:---:|:---:|
| ![Rising loop start](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/output2.png?raw=true) | ![Peak](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/output3.png?raw=true) | ![Falling loop end](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/output4.png?raw=true) |

---

## Step 2: Task, Computing Clock Cycles from the Assembly

The assembly program has three sections:

1. **Initialization:** sets the starting register values.
2. **Rising loop:** increases the output value from 0 to 43.
3. **Falling loop:** decreases the output value from 43 to 1.

A final **BEQ** instruction sends execution back to the start of the rising loop.

![Assembly Instructions](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/instruction.jpeg?raw=true)

### 2.1 Reference clock and PLL clock

The reference clock period is `(100 + 41.665) × 2 = 283.33 ns`. The PLL multiplies the reference by 8, so the core clock period is:

```
CLK period = 283.33 ns / 8 = 35.416 ns
```

![Timing calculation](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/timing.jpeg?raw=true)

### 2.2 Branch penalty

RVMYTH uses a 5-stage pipeline. When a branch is **taken**, two wrong-path instructions are already in the pipeline and must be flushed.

```
Taken branch     : 2 extra cycles
Not-taken branch : 0 extra cycles
```

| ![Branch cost 2](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/branch_cost_2.jpg?raw=true) | ![Branch cost 1](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/branch_cost_1.jpg?raw=true) |
|:---:|:---:|

### 2.3 Cycles per loop iteration

Each loop iteration has 3 instructions (ADD/SUB, ADDI, BNE):

```
Taken iteration     = 3 + 2 = 5 clock cycles
Not-taken iteration = 3 clock cycles   (final iteration of each loop)
```

---

## Step 3: Prediction by Hand (Before Simulating)

The full hand calculation (instructions per loop, iterations, extra instructions, branch cost) was done on paper **before** running the simulation.

### Rising loop (0 → 43)

![Rising Loop Calculation](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/rising_loop.jpg?raw=true)

### Falling loop (43 → 1)

![Falling Loop Calculation](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/falling%20loop.jpeg?raw=true)

### Total clock cycles: Method 1 (instruction count + branch penalty)

![Total cycles, method 1](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/total%20clock%20cycle%20-%20method%201.jpeg?raw=true)

### Total clock cycles: Method 2 (combined cost per iteration)

![Total cycles, method 2](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/total%20clock%20cycle%20-%20method%202.jpeg?raw=true)

### Predicted results

| Case | Clock cycles | Time at 35.416 ns / clock |
|---|---:|---:|
| First pass (includes initialization) | 430 | 430 × 35.416 ns = **15.229 µs** |
| Steady state (pass 2 onward) | 421 | 421 × 35.416 ns = **14.910 µs** |

The first pass is longer because it includes the initialization instructions. The steady-state period of **14.910 µs** is the period of one complete rise-and-fall of the DAC output.

---

## Step 4: Think and Answer, BEQ Target and Pass 1 vs Pass 2

**Where does the final BEQ jump back to?**
The final BEQ is at address 48. It jumps to **address 16**, which is instruction 4, the beginning of the rising loop.

![BEQ analysis](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/BEQ.jpeg?raw=true)

**Is the 2nd cycle different from the 1st?**
Yes. The BEQ target (address 16) is after the initialization, so the initialization instructions are **not executed again**. Pass 1 takes 430 clocks (with initialization) and pass 2 onward takes 421 clocks.

**Explaining the gap between prediction and measurement:**
- **Steady state:** no gap. 14.910 µs predicted and 14.910 µs measured.
- **First pass:** the measurement (15.177 µs) is slightly shorter than the 430 × 35.416 ns estimate (15.229 µs). The first few clocks after reset run at the initial **25 ns** period, before the PLL output reaches 35.416 ns. See the [comparison section](#analytical-vs-measured-comparison).

---

## Step 5: Think Further, Peak-to-Peak Measurement

**Question:** re-measure between two peaks (`RV_TO_DAC = 946`). Is the period still 14.910 µs? Why must a period always be measured between identical points?

### Measurements in GTKWave

| Measurement | Cursor A | Cursor B | Measured |
|---|---:|---:|---:|
| First pass (reset release → first `RV_TO_DAC = 0` at end of pass 1) | 0.120 µs | 15.297 µs | **15.177 µs** |
| Steady state, zero-to-zero (`RV_TO_DAC = 0` → next `RV_TO_DAC = 0`) | 15.298 µs | 30.208 µs | **14.910 µs** |
| Steady state, peak-to-peak (`RV_TO_DAC = 946`) | 7.895692 µs | 22.805828 µs | **14.910136 µs** |

**Peak-to-peak calculation:**

```
T = 22,805,828 ps − 7,895,692 ps = 14,910,136 ps = 14.910136 µs
```

**Answer:** yes, the peak-to-peak period is the same, 14.910 µs (421 clocks), identical to the zero-to-zero measurement.

### Snapshots

| First pass (reset release → first 0) | Zero-to-zero | Peak-to-peak |
|:---:|:---:|:---:|
| ![First pass measurement](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/first_pass_measurement.png?raw=true) | ![Zero to zero](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/zero_to_zero_measurement.png?raw=true) | ![Peak to peak](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/peak_to_peak_measurement.png?raw=true) |

### Why a period must be measured between identical points

A period is the time after which the waveform repeats exactly. The DAC input is not uniform within a cycle: it rises, peaks, falls and returns to zero, so different points on the waveform have different values and different phases. Measuring from one point to a **different** point (for example, a zero in one cycle to a non-matching point in the next) does not span exactly one period and gives a wrong value. Measuring between two points with the **same value and same phase** (zero-to-zero, or peak-to-peak) always gives the true period.

---

## Analytical vs Measured Comparison

| Case | Analytical | Measured | Difference | Error |
|---|---:|---:|---:|---:|
| Steady state (421 × 35.416 ns) | 14.910 µs | 14.910 µs | 0.000 µs | ~0% |
| First pass, all clocks at 35.416 ns (430 × 35.416 ns) | 15.229 µs | 15.177 µs | 0.052 µs | 0.34% |
| First pass, corrected (N = 5 clocks at 25 ns) | 15.177 µs | 15.177 µs | ~0 µs | ~0% |

Error = |measured − analytical| / analytical × 100.

### Why the first pass is shorter than 430 × 35.416 ns

After reset release, the first **N** clocks run at the initial **25 ns** period, before the PLL output updates to **35.416 ns**. Each of those clocks is `35.416 − 25 = 10.416 ns` shorter than a steady-state clock.

```
N ≈ (15.229 µs − 15.177 µs) / 10.416 ns ≈ 5

Corrected first pass = (N × 25 ns) + ((430 − N) × 35.416 ns)
                     = (5 × 25) + (425 × 35.416)
                     = 125 ns + 15,051.8 ns
                     ≈ 15.177 µs
```

With this correction the analytical first-pass value matches the measured 15.177 µs.

---

## Corrections Made After Review

| # | Review point | What was done |
|---|---|---|
| 1 | The second measurement started at 15.4393 µs, which is not the same point as the first (15.298 µs). | Re-measured between two identical points: `RV_TO_DAC = 0` at 15.298 µs and 30.208 µs, giving 14.910 µs. |
| 2 | Arithmetic slip (30.207 − 15.4393 = 14.768, not 14.714). | The wrong reference point was removed. The period is now taken between identical points only. |
| 3 | Conclusion said "<0.2% error in both cases" but the table said otherwise. | Conclusion rewritten to match the table. Steady state has ~0% error, and the first-pass difference is explained. |
| 4 | First pass: measure from reset release to the first return to 0, and explain why it is shorter than 430 × 35.416 ns. | Measured 0.120 µs → 15.297 µs = 15.177 µs. Explained by the first N clocks at 25 ns before the PLL updates. |
| 5 | Remove "clock-cycle alignment and measurement precision". | Removed. The causes are points 1-4 above. |
| 6 | Think further: peak-to-peak. | Peak-to-peak at `RV_TO_DAC = 946` also gives 14.910136 µs. |

---

## Code and Files

| Item | Location |
|---|---|
| Verilog sources (`vsdbabysoc.v`, `rvmyth.v`, `avsdpll.v`, `avsddac.v`, `clk_gate.v`) | [manili/VSDBabySoC `src/module`](https://github.com/manili/VSDBabySoC/tree/main/src/module) |
| Testbench (`testbench.v`) | `src/module/testbench.v` in the VSDBabySoC repository |
| Simulation commands | [Step 1](#step-1-baseline-simulation) of this README |
| Hand-drawn diagrams and calculations | `Task - 1/Images/` in this repository |
| GTKWave snapshots | `Task - 1/Images/` in this repository |

---

## Conclusion

The analytical steady-state period of **14.910 µs** (421 clocks × 35.416 ns) matches the GTKWave measurement between identical points exactly, both zero-to-zero (15.298 µs → 30.208 µs) and peak-to-peak at `RV_TO_DAC = 946` (14.910136 µs). The first pass (430 clocks) is longer than the steady state because it includes the initialization instructions, and the final BEQ jumps to address 16, so initialization is not repeated in later passes. The measured first pass of 15.177 µs is slightly shorter than the all-35.416 ns estimate of 15.229 µs because the first few (about 5) clocks run at 25 ns before the PLL output updates; with that correction, prediction and measurement agree. A period must always be measured between identical points (same value, same phase), because the waveform is not uniform within a cycle.

---

## References

- Hint repository: https://github.com/hemanthkumardm/SFAL-VSD-SoC-Journey/tree/main/12.%20VSDBabySoC%20Project
- Verilog source: https://github.com/manili/VSDBabySoC
