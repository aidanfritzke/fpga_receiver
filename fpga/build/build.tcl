# Builds the Basys 3 bitstream (VR-07).
#
# Usage: run build.bat, which finds Vivado and calls this script. To call it directly:
#     vivado -mode batch -source fpga/build/build.tcl
#
# The bitstream and reports go to fpga/build/out/. The build stops with an error, and
# writes no bitstream, on a critical warning, negative slack, an unsafe clock-domain
# crossing, or a system clock other than 98.333 MHz.
#
# To program the board:
#   1. Disconnect the amplifier and speakers, set JP1 on the Pmod I2S2 to SLV, and plug
#      the Pmod into port JA.
#   2. In Vivado: Open Hardware Manager, Open target, Auto Connect, Program device, and
#      select fpga/build/out/receiver_top.bit.
#   The board loses the design when it powers off.
#
# To use a Vivado GUI project instead, create an RTL project for xc7a35tcpg236-1 outside
# the repository, then run these in its Tcl Console with the path to this repository:
#     set design C:/path/to/fpga_receiver/fpga/design
#     add_files [glob $design/rtl/*.vhd]
#     add_files -fileset constrs_1 [glob $design/constraints/*.xdc]
#     set_property file_type {VHDL 2008} [get_files *.vhd]
#     set_property used_in_synthesis false [get_files receiver_timing.xdc]
#     set_property top receiver_top [current_fileset]
# A GUI project does not run the checks in this script, so do not release from one.
#
# To waive a critical warning, lower its severity here with set_msg_config and give
# the reason in a comment.

set PART              xc7a35tcpg236-1
set TOP               receiver_top
set SYS_CLK_MHZ       98.333
set CLK_TOLERANCE_MHZ 0.02

set buildDir  [file dirname [file normalize [info script]]]
set designDir [file join [file dirname $buildDir] design]
set outDir    [file join $buildDir out]

proc require {condition message} {
  if {![uplevel 1 [list expr $condition]]} {
    error "BUILD FAILED: $message"
  }
}

proc requireNoCriticalWarnings {step} {
  set count [get_msg_config -count -severity {CRITICAL WARNING}]
  require {$count == 0} "$count critical warning(s) after $step; see the log"
}

# Sources: packages first, because the modules depend on them
file mkdir $outDir
file delete -force [file join $outDir $TOP.bit]
set packages [lsort [glob [file join $designDir rtl *_pkg.vhd]]]
set modules  [lsort [glob [file join $designDir rtl *.vhd]]]
foreach package $packages {
  set modules [lsearch -all -inline -not -exact $modules $package]
}
read_vhdl -vhdl2008 [concat $packages $modules]
read_xdc [list [file join $designDir constraints basys3.xdc]]

# Synthesis and implementation
synth_design -top $TOP -part $PART
read_xdc [list [file join $designDir constraints receiver_timing.xdc]]
opt_design
place_design
phys_opt_design
route_design

# Reports
write_checkpoint -force [file join $outDir $TOP.dcp]
report_timing_summary -report_unconstrained -warn_on_violation -file [file join $outDir timing.rpt]
report_utilization -file [file join $outDir utilization.rpt]
report_clocks -file [file join $outDir clocks.rpt]
report_cdc -details -file [file join $outDir cdc.rpt]
report_drc -file [file join $outDir drc.rpt]
report_methodology -file [file join $outDir methodology.rpt]

# Checks
foreach {name delayType} {setup max hold min} {
  set path [get_timing_paths -delay_type $delayType -max_paths 1 -nworst 1]
  require {[llength $path] == 1} "no $name timing path found; the clocks are not constrained"
  set slack [get_property SLACK $path]
  puts "Worst $name slack: $slack ns"
  require {$slack >= 0} "negative $name slack: $slack ns; see timing.rpt"
}

foreach severity {Critical Warning} {
  set crossings [report_cdc -details -severity $severity -return_string]
  require {![regexp {CDC-\d+} $crossings]} "unsafe clock-domain crossing; see cdc.rpt"
}

set sysClkMhz [expr {1000.0 / [get_property PERIOD [get_clocks clkSys]]}]
puts [format "System clock: %.3f MHz" $sysClkMhz]
require {abs($sysClkMhz - $SYS_CLK_MHZ) <= $CLK_TOLERANCE_MHZ} "the system clock is $sysClkMhz MHz, not $SYS_CLK_MHZ MHz"

requireNoCriticalWarnings implementation

# Bitstream
set bitFile [file join $outDir $TOP.bit]
write_bitstream -force $bitFile
if {[get_msg_config -count -severity {CRITICAL WARNING}] > 0} {
  file delete -force $bitFile
}
requireNoCriticalWarnings write_bitstream
puts "BUILD PASSED: $bitFile"
