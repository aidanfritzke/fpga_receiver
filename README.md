# 1.0 Receiver

This repo holds the FPGA HDL for a stereo receiver. It will probably hold the hardware schematics as well when I get there. First build will be on a breadboard. 

An FPGA (Xilinx ARTIX-7 on the Digilent Basys 3 dev board) takes line-level audio from a 3.5 mm input, applies volume, a three-band EQ and a limiter at 48 kHz, and drives a TPA3116D2 amplifier board and a pair of full-range speakers. Push buttons control volume and mute, and a UART adjusts every setting. The 7-segment display shows the BPM of the music.

```
3.5 mm source -> Pmod I2S2 line in -> FPGA -> Pmod I2S2 line out -> TPA3116D2 board -> speakers
```

Audio moves between blocks over AXI4-Stream, and every configurable block has an AXI4-Lite register interface. The full design is in [docs/receiver_requirements_architecture_v1.md](docs/receiver_requirements_architecture_v1.md).

Status: early development. The I2S passthrough (line in to line out) is written and bit-exact in simulation. Built in Vivado and run on board, clean audio at line out.

FPGA implementation by Claude Opus 5.5 with comments-by-humans (github.com/aidanfritzke/comments-by-humans).

## Milestones

| # | Milestone | Exit condition | Status |
| --- | --- | --- | --- |
| 1 | Documents and package names updated for the receiver | Regression passes | Complete (commit c9a4af1) |
| 2 | I2S passthrough over AXI4-Stream, constraints, build script | Clean audio at line out; bit-exact in simulation | Complete (commit 88c83cb) |
| 3 | `control_hub`, registers, UART and volume | Volume changes over UART with no zipper noise; revision registers read correctly | In Progress |
| 4 | Limiter | PR-17 passes; threshold set for the amplifier and speakers | Not Started |
| 5 | EQ | Within the VR-05 limit against the reference | Not Started |
| 6 | Buttons | The buttons and the UART control the same volume and mute settings | Not Started |
| 7 | Basys3 LEDs pulse with volume | TBD | Not Started |
| 8 | BPM detection and display | PR-19 passes | Not Started |
| 9 | Measure and publish | Bench report, traceability table, tagged release | Not Started |
| 10 | More FPGA specific features | TBD | Not Started |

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

Requires Vivado. Build the bitstream on Windows by double-clicking `fpga/build/build.bat`, or with:

```
fpga\build\build.bat
```

It finds Vivado and runs `fpga/build/build.tcl`, whose header also explains how to program the board and how to use a Vivado GUI project. The bitstream and reports go to `fpga/build/out/`. The build stops without a bitstream if timing, warnings, clock crossings or the system clock frequency fail their checks.
