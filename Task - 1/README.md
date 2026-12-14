# VSDBabySoC - RISC-V Assembly code Analysis

## 1. Objective

The objective of this task is to calculate the theoretical period of one complete rising and falling DAC output waveform by analyzing the RISC-V assembly program.

The calculated clock cycles and waveform period are then compared with the actual simulation results obtained using Icarus Verilog and GTKWave.

The analysis includes:
- Understanding the VSDBabySoC architecture.
- Analyzing the RISC-V assembly instructions.
- Calculating rising and falling loop iterations.
- Calculating branch penalties.
- Determining the first-pass and second-pass clock cycles.
- Measuring the DAC output period in GTKWave.

---

## 2. VSDBabySoC Architecture

VSDBabySoC is a mixed-signal System-on-Chip consisting of three major IP blocks:

1. PLL (Phase-Locked Loop)
2. RISC-V processor (RVMYTH)
3. DAC (Digital-to-Analog Converter)

### Block Diagram

![VSDBabySoC Block Diagram](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/block%20diagram.jpeg)

### Working Explanation

**PLL:**
The PLL receives the reference clock (REF) and generates a faster clock signal. The multiplication factor used in this design is 8.

**RISC-V Core:**
The RVMYTH processor executes the assembly instructions stored in its instruction memory. It generates increasing and decreasing digital values.

**DAC:**
The DAC receives the 10-bit digital value from the RISC-V processor and converts it into a corresponding analog output voltage.

**Signal Flow:**

REF → PLL → clk → RISC-V Core → RV_TO_DAC[9:0] → DAC → OUT

---

## 3. RISC-V Assembly Instruction Analysis

![Assembly Instructions](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/instruction.jpeg)

The assembly program contains three major sections:

1. Initialization
2. Rising loop
3. Falling loop

The initialization section sets the starting values of the registers.

The rising loop increases the digital output value from 0 to 43.

The falling loop decreases the digital output value from 43 to 1.

The final BEQ instruction transfers execution back to the beginning of the rising loop.

---

## 4. Rising Loop Calculation

The rising loop increases the output value from 0 to 43.

![Rising Loop Calculation](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/rising_loop.jpg)

---

## 5. Falling Loop Calculation

The falling loop decreases the output value from 43 to 1.

![Falling Loop Calculation](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/falling%20loop.jpeg)

---

## 6. Branch Penalty Calculation

The branch penalty is assumed to be two clock cycles for every taken branch, because the RVMYTH processor uses a 5-stage pipeline. When a branch (BNE) is taken, two following instructions may already have entered the pipeline.

These instructions belong to the wrong execution path and must be flushed.

Example:
```
ADD  x1, x2, x3
BNE  x1, x0, LOOP
ADD  x4, x5, x6
SUB  x7, x8, x9
```

When the BNE condition is TRUE:
- Two wrong-path instructions are flushed.
- The PC redirects to the branch target (LOOP).
- Two pipeline cycles are lost.
```
Branch cost:
Taken branch     : 2 extra cycles
Not-taken branch : 0 extra cycles
```

| ![Branch Cost Calculation](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/branch_cost_2.jpg) | ![Branch Cost Calculation](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/branch_cost_1.jpg) |
|:---:|:---:|



---

## 7. Total Clock Cycle Calculation - Method 1



In this method, we calculate the number of instructions executed in each loop and separately add the branch penalty (Instruction Count + Branch Penalty Method).

![Complete Clock Cycle Calculation](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/total%20clock%20cycle%20-%20method%201.jpeg)



---
## 7.1 Total Clock Cycle Calculation - Method 2

Instead of calculating instruction cycles and branch penalties separately, the total clock cycles can be calculated by combining both costs.

Calculation Principle
Each loop iteration contains:
- 3 instruction cycles (ADD/SUB, ADDI, BNE)
- 2 additional cycles for a taken branch

Note: The 5 cycles/iteration applies to a taken loop iteration because each iteration contains 3 instructions and the taken BNE adds a 2-cycle branch penalty. The final non-taken BNE is handled separately.
  
Therefore:
```
Taken iteration = 3 + 2 = 5 clock cycles

Not-taken iteration = 3 clock cycles
```
![Complete Clock Cycle Calculation](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/total%20clock%20cycle%20-%20method%202.jpeg)


## 8. Reference Clock and PLL Clock Calculation

![Complete Clock Cycle Calculation](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/timing.jpeg)

The first pass includes initialization, whereas the second pass starts directly from the rising loop.

Therefore, the expected steady-state waveform period is approximately **14.910 µs**.


---

## 9. Final BEQ Instruction Analysis

The final BEQ instruction is located at address 48.

![Complete Clock Cycle Calculation](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/BEQ.jpeg)

Therefore, the BEQ jumps to address 16, corresponding to instruction 4 (the beginning of the rising loop).

The initialization instructions are not executed again.

This is why the first and second passes have different clock-cycle counts.

---

## 11. Pre-Synthesis Simulation

Pre-synthesis is the simulation of RTL (Register Transfer Level) Verilog code before converting it into a gate-level netlist.

It is used to verify the functional behavior of the design and check whether the RTL produces the expected outputs.

The design is simulated using Icarus Verilog and the generated VCD file is inspected using GTKWave.

Simulation Commands
```
git clone https://github.com/manili/VSDBabySoC.git

cd VSDBabySoC
```

//iverilog command
```
iverilog -o output/pre_synth_sim/pre_synth_sim.out -DPRE_SYNTH_SIM \
    -I src/include -I src/module \
    src/module/testbench.v 
    
cd output/pre_synth_sim
 
./pre_synth_sim.out
```

//Open the generated waveform:
```
gtkwave output/pre_synth_sim/pre_synth_sim.vcd
```
Simulation Output

![Complete Clock Cycle Calculation](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/ouput1.png)

| **Rising loop-Starting** <br> ![image](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/output2.png) | **Peak** <br> ![image](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/output3.png)| **Falling loop-Ended** <br> ![image](https://github.com/Indhumuraliraj/VSDBabySoC-Design/blob/main/Task%20-%201/Images/output4.png)|
|:---:|:---:|:---:|

Obsercation
| Parameter | GTKWave Measurement | Final measurement
|---|---:|---:|
| First-pass period | 0.120 - 15.297 | 15.177 |
| Steady-state period | 15.298 - 30.208 | 14.9010 |


---## 12. Analytical vs Measured Comparison

| Parameter | Analytical Prediction | GTKWave Measurement | Difference | Percentage Error |
|---|---:|---:|---:|---:|
| First-pass period | 15.228 µs | 15.177 µs | 0.051 µs | 0.335% |
| Steady-state period | 14.910 µs | 14.910 µs | 0.000 µs | 0.000% |

### **Observations**

1. **First-pass period:** The analytical prediction is 15.228 µs, whereas the GTKWave measurement is 15.177 µs. The difference is 0.051 µs (51 ns), corresponding to an error of approximately 0.335%. This small difference occurs because the initial clock cycles run at 25 ns before the PLL output clock settles to its divided frequency.

2. **Steady-state period:** Both the analytical prediction and GTKWave measurement are 14.910 µs. The difference is 0.000 µs, showing an exact agreement between the calculated and measured steady-state periods.

3. **Consistent waveform period:** Measuring between identical points in successive waveform cycles, such as two consecutive occurrences of **`RV_TO_DAC = 0`**, gives a period of 14.910 µs (421 clock cycles).
   
---
1. First-pass period
Your GTKWave measurements:
- Reset release = 120 ns
- First return of RV_TO_DAC = 0 = 337500 ps
Convert to the same unit:
\[
337500\ ps = 337.5\ ns
\]

Therefore,
\[
T_{first}=337.5-120
\]

\[
\boxed{T_{first}=217.5\ ns}
\]

Check this measurement
217.5 ns is only a small fraction of the expected 15.2 µs first-pass execution period. This suggests that 337500 ps may not be the first return to zero after the processor starts executing.
2. Peak-to-peak measurement
Your two peak timestamps:
- First peak = 7,895,692 ps
- Second peak = 22,805,828 ps
\[
T=22,805,828-7,895,692
\]

\[
=14,910,136\ ps
\]

\[
\boxed{T=14.910136\ \mu s}
\]

Matches analytical period
This is approximately 14.910 µs, matching your steady-state analytical prediction.
## **13. Conclusion**

The analytical predictions were compared with the actual waveform measurements obtained using GTKWave. Both first-pass and steady-state periods show good agreement.

- **First-pass period:** The analytical prediction is 15.228 µs, while the measured value is 15.177 µs, resulting in a difference of 0.051 µs (0.335% error). This difference occurs because the initial clock cycles run at 25 ns before the PLL output clock settles to its divided frequency.
- **Steady-state period:** Both the analytical and measured values are 14.910 µs, with zero difference. This confirms that the steady-state execution takes 421 clock cycles.

The first pass takes longer than the steady-state execution because it includes the initialisation instructions. After the first pass, the BEQ instruction branches back to address 16 instead of repeating the initialisation sequence. Consequently, the processor follows a consistent execution pattern during subsequent passes.

The steady-state period was verified by measuring between identical points in successive waveform cycles. Measuring between identical points is important to obtain the correct waveform period.

Overall, the GTKWave measurements validate the analytical timing calculations.The steady-state result matches exactly, while the first-pass result has only a small deviation of approximately 0.335%, explained by the initial clock behaviour before PLL settling.
---


## 14. Project References

- https://github.com/manili/VSDBabySoC
- https://github.com/hemanthkumardm/SFAL-VSD-SoC-Journey/tree/main/12.%20VSDBabySoC%20Project
