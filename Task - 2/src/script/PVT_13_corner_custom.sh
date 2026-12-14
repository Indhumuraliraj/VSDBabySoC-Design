#!/bin/bash

mkdir -p sta_output/custom

# SKY130 PDK Liberty Library Root
LIB_ROOT="/home/indhu/.ciel/ciel/sky130/versions/90e033ba34bd5ee3091c8ea0d61c04c5f038fd74/sky130A/libs.ref/sky130_fd_sc_hd/lib"

# Custom PLL and DAC libraries
PLL_LIB="./lib/avsdpll.lib"
DAC_LIB="./lib/avsddac.lib"

corners=(
"sky130_fd_sc_hd__tt_025C_1v80.lib"
"sky130_fd_sc_hd__ff_100C_1v65.lib"
"sky130_fd_sc_hd__ff_100C_1v95.lib"
"sky130_fd_sc_hd__ff_n40C_1v56.lib"
"sky130_fd_sc_hd__ff_n40C_1v65.lib"
"sky130_fd_sc_hd__ff_n40C_1v76.lib"
"sky130_fd_sc_hd__ss_100C_1v40.lib"
"sky130_fd_sc_hd__ss_100C_1v60.lib"
"sky130_fd_sc_hd__ss_n40C_1v28.lib"
"sky130_fd_sc_hd__ss_n40C_1v35.lib"
"sky130_fd_sc_hd__ss_n40C_1v40.lib"
"sky130_fd_sc_hd__ss_n40C_1v44.lib"
"sky130_fd_sc_hd__ss_n40C_1v76.lib"
)

for lib in "${corners[@]}"
do

    name="${lib%.lib}"

    echo "======================================"
    echo "CUSTOM STA: $name"
    echo "======================================"

    if [ ! -f "$LIB_ROOT/$lib" ]; then
        echo "ERROR: Missing library $LIB_ROOT/$lib"
        continue
    fi

    cat > /tmp/custom_sta.tcl <<EOF

read_liberty $LIB_ROOT/$lib
read_liberty $PLL_LIB
read_liberty $DAC_LIB

read_verilog ../output/post_synth_sim/vsdbabysoc.synth.v

link_design vsdbabysoc

read_sdc ./sdc/vsdbabysoc_custom.sdc

puts "======================================"
puts "CORNER: $name"
puts "SDC: CUSTOM"
puts "CLOCK PERIOD: 10.25 ns"
puts "SETUP UNCERTAINTY: 0.40 ns"
puts "HOLD UNCERTAINTY: 0.05 ns"
puts "======================================"

check_setup -verbose

puts "WORST SETUP PATH"
report_checks -path_delay max -fields {slew cap input_pins fanout} -digits 4

puts "WORST HOLD PATH"
report_checks -path_delay min -fields {slew cap input_pins fanout} -digits 4

puts "WORST SETUP SLACK"
report_worst_slack -max -digits 4

puts "WORST HOLD SLACK"
report_worst_slack -min -digits 4

puts "WNS"
report_wns -digits 4

puts "TNS"
report_tns -digits 4

EOF

    if sta -exit /tmp/custom_sta.tcl \
        > "sta_output/custom/${name}.txt" 2>&1; then

        echo "SUCCESS: $name"

    else

        echo "FAILED: $name - Check its report file"

    fi

done

echo "======================================"
echo "CUSTOM STA COMPLETED"
echo "======================================"
