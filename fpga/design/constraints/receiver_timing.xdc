# Clock names and I2S pin timing for receiver_top.
# build.tcl reads this file after synthesis, because it names pins in the netlist.

# Name the MMCM output so that reports and build.tcl can refer to it.
create_generated_clock -name clkSys [get_pins clkGen/mmcm/CLKOUT0]

# I2S pin timing
#
# SCLK is clkSys / 32, so data has half an SCLK period (16 clkSys cycles, 162.7 ns)
# between the falling edge that changes it and the rising edge that samples it.
# These constraints limit each pin path to 3 clkSys cycles (30.5 ns). The clock pins
# are also one cycle (10.2 ns) late, because of their output registers. That leaves:
#   DAC setup:  17 cycles - 30.5 ns              = 142 ns, against 20 ns needed
#   DAC hold:   32 - 17 cycles - 30.5 ns         = 122 ns, against 20 ns needed
#   ADC SDOUT:  16 cycles - 10.2 - 30.5 - 30.5 ns = 91 ns allowed after SCLK falls
# Hold checks at the pins are off, because data is stable for many cycles around
# the edge that samples it.
set_output_delay -clock clkSys 0.000 [get_ports {dacMclkOut dacLrckOut dacSclkOut dacSdataOut adcMclkOut adcLrckOut adcSclkOut}]
set_multicycle_path -setup 3 -to [get_ports {dacMclkOut dacLrckOut dacSclkOut dacSdataOut adcMclkOut adcLrckOut adcSclkOut}]
set_false_path -hold -to [get_ports {dacMclkOut dacLrckOut dacSclkOut dacSdataOut adcMclkOut adcLrckOut adcSclkOut}]

set_input_delay -clock clkSys 0.000 [get_ports adcSdataIn]
set_multicycle_path -setup 3 -from [get_ports adcSdataIn]
set_false_path -hold -from [get_ports adcSdataIn]
