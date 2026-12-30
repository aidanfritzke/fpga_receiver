# Basys 3 pins, board clock and configuration settings for receiver_top.
# FPGA pins: Digilent Basys-3-Master.xdc. Pmod pins: Pmod I2S2 reference manual.

# 100 MHz oscillator
set_property -dict {PACKAGE_PIN W5 IOSTANDARD LVCMOS33} [get_ports clkIn]
create_clock -name clkIn -period 10.000 [get_ports clkIn]

# JA pins 1 to 4: line-out converter (DAC)
set_property -dict {PACKAGE_PIN J1 IOSTANDARD LVCMOS33} [get_ports dacMclkOut]
set_property -dict {PACKAGE_PIN L2 IOSTANDARD LVCMOS33} [get_ports dacLrckOut]
set_property -dict {PACKAGE_PIN J2 IOSTANDARD LVCMOS33} [get_ports dacSclkOut]
set_property -dict {PACKAGE_PIN G2 IOSTANDARD LVCMOS33} [get_ports dacSdataOut]

# JA pins 7 to 10: line-in converter (ADC)
set_property -dict {PACKAGE_PIN H1 IOSTANDARD LVCMOS33} [get_ports adcMclkOut]
set_property -dict {PACKAGE_PIN K2 IOSTANDARD LVCMOS33} [get_ports adcLrckOut]
set_property -dict {PACKAGE_PIN H2 IOSTANDARD LVCMOS33} [get_ports adcSclkOut]
set_property -dict {PACKAGE_PIN G3 IOSTANDARD LVCMOS33} [get_ports adcSdataIn]

# Configuration bank voltage and QSPI flash boot
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CONFIG_MODE SPIx4 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
set_property BITSTREAM.CONFIG.CONFIGRATE 33 [current_design]
