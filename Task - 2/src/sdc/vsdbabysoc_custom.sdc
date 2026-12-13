set_units -time ns

create_clock -name clk -period 10.25 [get_pins {pll/CLK}]

set_clock_uncertainty -setup 0.40 [get_clocks clk]

set_clock_uncertainty -hold 0.05 [get_clocks clk]
