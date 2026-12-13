#!/bin/bash

mkdir -p sta_output/reference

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
    echo "REFERENCE STA: $name"
    echo "======================================"

    # Check whether the library exists
    if [ ! -f "./lib/$lib" ]; then
        echo "ERROR: Missing library ./lib/$lib"
        continue
    fi

    # Generate OpenSTA Tcl script
    cat > /tmp/reference_sta.tcl <<EOF

read_liberty ./lib/$lib
read_liberty ./lib/avsdpll.lib
read_liberty ./lib/avsddac.lib

read_verilog ../output/post_synth_sim/vsdbabysoc.synth.v

link_design vsdbabysoc

read_sdc ./sdc/vsdbabysoc_reference.sdc

puts "======================================"
puts "CORNER: $name"
puts "SDC: REFERENCE"
puts "CLOCK PERIOD: 10 ns"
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

    # Execute OpenSTA and save its output
    if sta -exit /tmp/reference_sta.tcl \
        > "sta_output/reference/${name}.txt" 2>&1; then

        echo "SUCCESS: $name"

    else

        echo "FAILED: $name - Check its report file"

    fi

done

echo "======================================"
echo "REFERENCE STA COMPLETED"
echo "======================================"
