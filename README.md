# 1.0 Receiver

This repo holds the FPGA HDL for a stereo receiver. It will probably hold the hardware schematics as well when I get there. First build will be on a breadboard. 

An FPGA (Xilinx ARTIX-7 on the Digilent Basys 3 dev board) takes line-level audio from a 3.5 mm input, applies volume, a three-band EQ and a limiter at 48 kHz, and drives a TPA3116D2 amplifier board and a pair of full-range speakers. A knob and a UART adjust the same settings. The 7-segment display shows the BPM of the music.

```
3.5 mm source -> Pmod I2S2 line in -> FPGA -> Pmod I2S2 line out -> TPA3116D2 board -> speakers
```

Audio moves between blocks over AXI4-Stream, and every configurable block has an AXI4-Lite register interface. The full design is in [docs/receiver_requirements_architecture_v1.md](docs/receiver_requirements_architecture_v1.md).

Status: early development. The I2S passthrough (line in to line out) is written and bit-exact in simulation. It has not been built in Vivado or run on the board yet.

The project started as a two-deck DJ mixer with an STM32 control surface. That version is in the git history.

FPGA implementation by Claude Opus 5.5 with comments-by-humans (github.com/aidanfritzke/comments-by-humans).

## FPGA regression

Requires GHDL and VUnit (`pip install vunit_hdl`). Run every testbench with:

```
python fpga/sim/run.py
```

A pre-commit hook runs the same regression and blocks the commit if any test fails. Enable it once per clone:

```
git config core.hooksPath .githooks
```

## FPGA build

Requires Vivado. Build the bitstream with:

```
vivado -mode batch -source fpga/build/build.tcl
```

The bitstream and reports go to `fpga/build/out/`. The build stops without a bitstream if timing, warnings, clock crossings or the system clock frequency fail their checks.
