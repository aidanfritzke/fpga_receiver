# FPGA stereo receiver: requirements and architecture

Dec 29, 2026 · @fritzke · Document revision 1.3

An FPGA based stereo receiver.

### Revision history

| Revision | Date | Changes |
| --- | --- | --- |
| 1.0 | Dec 28, 2026 | First release for the receiver |
| 1.1 | Dec 28, 2026 | Infrared remote removed from v1; the controls are the rotary encoder and the UART |
| 1.2 | Dec 29, 2026 | Modules that use vendor primitives exempted from VR-01 and verified in vendor tool |
| 1.3 | Dec 29, 2026 | Rotary encoder replaced by the Basys 3 buttons: BTNU and BTND for volume, BTNC for mute. EQ is set over the UART only. LEDs show volume pulses instead of status flags. Milestones updated |

## Overview

A Digilent Basys 3 takes stereo line-level audio from a 3.5 mm input, applies volume, a three-band EQ and a limiter, and drives a TPA3116D2 amplifier board and a pair of full-range speakers. Push buttons control volume and mute, and a UART adjusts every setting. The FPGA also estimates the tempo of the music and shows it on the 7-segment display.

```
3.5 mm source -> Pmod I2S2 line in -> FPGA -> Pmod I2S2 line out -> TPA3116D2 board -> speakers
```

### Goals (v1)

- One stereo input and one stereo output, processed at 48 kHz.
- Volume, bass, mid and treble controls with no clicks or zipper noise.
- A limiter that protects the amplifier and speakers.
- AXI4-Stream between audio blocks and AXI4-Lite control on every configurable block.
- BPM on the 7-segment display.
- Every RTL module covered by a self-checking testbench in an automated regression.
- Every bitstream traceable to its source through read-only revision registers.

### Out of scope (v1)

- A crossover, a subwoofer output or active two-way speakers. These need a second Pmod I2S2 and more amplifier channels.
- S/PDIF, Bluetooth and USB audio. See Adding a digital input later.
- A phono preamp, microphone inputs, a custom PCB and an enclosure.
- An infrared remote. `control_hub` can take another command source later without changing any other block.
- A microcontroller or soft processor.

### Platform

| Component | Role | Key specs |
| --- | --- | --- |
| Digilent Basys 3 (AMD Artix-7 XC7A35T, speed grade -1) | All processing and control | 90 DSP slices, 1,800 Kb block RAM, 100 MHz oscillator, 7-segment display, 16 LEDs, 16 switches, 5 push buttons, USB-UART, 4 Pmod ports |
| Digilent Pmod I2S2 (x1) | Line in and line out | 24-bit stereo ADC (CS5343) and DAC (CS4344), 3.5 mm jacks |
| TPA3116D2 amplifier board | Speaker power amplifier | Stereo class-D; supply voltage and gain depend on the board |

## Functional requirements

v1 is complete when every Must requirement passes. FR numbers are new in this document and do not match the mixer document.

| ID | Requirement | Priority |
| --- | --- | --- |
| FR-01 | Stereo line input and stereo line output through one Pmod I2S2. | Must |
| FR-02 | Volume from mute, then -60 dB to 0 dB in 1 dB steps. | Must |
| FR-03 | Bass, mid and treble controls, each +/-12 dB in 1 dB steps. | Must |
| FR-04 | Stereo-linked peak limiter with an adjustable threshold. The output never exceeds the threshold. | Must |
| FR-05 | Every configurable block has an AXI4-Lite register interface. | Must |
| FR-06 | Basys3 BTNU is volume up and BTND is volume down. Both buttons and the UART change the same registers. A change made by one is seen by the other. | Must |
| FR-07 | Pop-free power-up: the output stays muted until the clocks and converters have settled, then ramps to a low default volume. | Must |
| FR-08 | BPM of steady-beat music shown on the 7-segment display, from 70 to 180. Dashes are shown when there is no confident result. | Must |
| FR-09 | After any control change, the display shows the new value for 2 s. At power-up it shows the FPGA revision for 2 s. | Should |
| FR-10 | Mute from BTNC and the UART. | Must |
| FR-11 | Read-only registers hold the FPGA revision, git commit and build time. | Must |
| FR-12 | Test tone, set by a board switch: a 1 kHz sine replaces the input. It passes through volume and the limiter. | Should |
| FR-13 | Bypass, set by a board switch: input goes to output unchanged, for bench measurement only. | Should |
| FR-14 | Custom EQ coefficients can be loaded over the UART. | Could |
| FR-15 | LEDs show dynamic volume pulses | Should |

**Bypass removes the volume control and the limiter.** Disconnect the amplifier or speakers before using it.

## Performance requirements

PR and VR numbers keep their mixer-document meaning where code already refers to them. Retired numbers (PR-12, PR-13, VR-09) are not reused.

| ID | Requirement | Target | Verified by |
| --- | --- | --- | --- |
| PR-01 | Sample rate | About 48 kHz (48.014 kHz with the chosen MMCM settings) | Clock measurement |
| PR-02 | Converter word length | 24-bit in and out | Inspection |
| PR-03 | Internal precision | 32-bit audio words; digital-path noise at or below -120 dBFS at 0 dB volume, flat EQ | Simulation against the reference |
| PR-04 | Headroom | No internal saturation with a 0 dBFS input at any combination of table EQ settings | Simulation, worst-case vectors |
| PR-05 | FPGA latency | At most 68 samples (1.42 ms): 4 for the I2S interfaces and processing, 64 for limiter look-ahead | Simulation |
| PR-06 | End-to-end latency | Under 3 ms from analog in to analog out | Loopback impulse |
| PR-07 | Frequency response | 20 Hz to 20 kHz within +/-0.5 dB with EQ flat | Audio analyzer sweep |
| PR-08 | Bypass transparency | Bit-exact from input to output in bypass | Simulation |
| PR-09 | Distortion and noise | Set by the converters at line out; measured values reported at line out and at the speaker terminals | Audio analyzer |
| PR-10 | Control smoothing | No audible zipper noise; volume ramps of about 5 ms | Sweeps and spectrogram |
| PR-11 | Control latency | At most 50 ms from a button press or a complete UART command to the audio | Logic analyzer |
| PR-14 | Timing and resources | Timing met with positive slack; at most 50% of LUTs, block RAM and DSP slices | Vivado reports |
| PR-15 | Input range | No clipping up to 0.66 Vrms | Signal generator |
| PR-16 | Saturation | All internal arithmetic saturates instead of wrapping, and any saturation sets a sticky OVERFLOW flag | Simulation, worst-case vectors |
| PR-17 | Limiter ceiling | Output peak never above the threshold, for any input | Simulation, randomized |
| PR-18 | Stream integrity | No dropped or repeated frames in a one-hour run | RX_OVERRUN and TX_UNDERRUN flags |
| PR-19 | BPM accuracy | Within +/-2 BPM on click tracks and steady-beat test files from 70 to 180 BPM, with half- and double-tempo results reported separately | Simulation and bench |

## Verification requirements

| ID | Requirement | Priority |
| --- | --- | --- |
| VR-01 | Every RTL module has a self-checking VUnit testbench that reports pass or fail with no waveform inspection. Packages that hold only constants are exempt. So are `receiver_top` and the modules that instantiate vendor primitives (`clk_gen` and `i2s_clk_out`), because GHDL has no models of those primitives. They hold only instances and wiring, and are verified in the vendor tool under VR-07. | Must |
| VR-02 | One command (`python fpga/sim/run.py`) runs the full regression. | Must |
| VR-03 | The full regression passes before every merge to the main branch and every bitstream release. | Must |
| VR-04 | Every bug found after a module's testbench passes gets a test that reproduces it. | Must |
| VR-05 | The EQ and limiter match a Python floating-point reference using the same quantized coefficients, with RMS error at or below -120 dBFS. Exact blocks match bit for bit. | Must |
| VR-06 | Randomized tests use fixed, logged seeds. | Must |
| VR-07 | The Vivado build runs from a script and fails on negative slack, unwaived critical warnings, undocumented clock-domain crossings, or a system clock other than 98.333 MHz. | Must |
| VR-08 | The regression runs on every push, in GitHub Actions with GHDL. | Should |
| VR-10 | Every Must requirement maps to at least one test or measurement in a traceability table. | Should |
| VR-11 | Code and functional coverage reports. | Could |
| VR-12 | Every AXI4-Stream block is tested with random stalls on both sides, and a protocol checker watches every stream. Every AXI4-Lite block is tested for legal, undefined and read-only accesses. | Must |

## System architecture

Solid arrows are AXI4-Stream audio or data. Dashed arrows are AXI4-Lite control.

```mermaid
flowchart LR
    adc["Pmod I2S2 ADC"] --> rx["i2s_rx"]
    rx --> sel["input_select"]
    tone["test_tone"] --> sel
    sel --> tap["axis_tap"]
    tap --> vol["axis_volume"]
    vol --> eq["axis_biquad<br/>bass, mid, treble"]
    eq --> lim["axis_limiter"]
    lim --> tx["i2s_tx"]
    tx --> dac["Pmod I2S2 DAC"]
    tap --> bpm["bpm_detect"]
    bpm --> seg["seg7_driver"]

    buttons["Buttons"] --> hub["control_hub"]
    uart["UART"] --> hub
    hub -.-> dec["axil_decoder"]
    dec -.-> vol
    dec -.-> eq
    dec -.-> lim
    dec -.-> bpm
    dec -.-> seg
    dec -.-> sys["system_regs"]
```

### Key decisions

1. **The limiter is the last processing block.** It sees the signal after volume and EQ, so its threshold is a true limit on what reaches the amplifier.
2. **BPM detection taps the audio before the volume control**, so the result does not depend on listening level.
3. **`control_hub` is the only AXI4-Lite master.** The buttons and the UART send it commands, and it completes one before starting the next. They can therefore never overwrite each other's read-modify-write.
4. **Registers hold settings, not gains.** Volume and EQ registers hold step numbers, and each block looks up its own gains and coefficients in ROM. The control logic needs no dB math, and a UART read returns the setting directly.
5. **The buttons step the volume.** A potentiometer has a fixed position that would disagree with the volume as soon as the UART changed it.
6. **The FPGA is the clock master**, so all logic runs in one clock domain.

## FPGA architecture

### Clocking and timing

- An MMCM turns the 100 MHz oscillator into the 98.333 MHz system clock: D = 5, M = 59, O = 12, with a 1,180 MHz VCO. All three values are integers, which avoids the extra jitter of fractional mode. Fs is 48.014 kHz (+0.03%).
- `audio_timebase` derives MCLK = sys/8 (256 Fs), SCLK = sys/32 (64 Fs) and LRCK = sys/2048 (Fs). The clocks leave the chip through ODDR registers.
- Each frame is 2,048 system clock cycles. All processing for a frame finishes well inside that.
- Only `i2s_rx`, `i2s_tx` and `test_tone` use the timebase. Every other audio block runs from the stream handshake, so it works at any sample rate that leaves enough cycles.
- Reset is synchronous and active-high, released once the MMCM reports lock. AXI defines an active-low reset, so any Xilinx IP added later needs an inverted copy.

### Audio stream (AXI4-Stream)

| Item | Rule |
| --- | --- |
| TDATA | 32-bit signed Q5.26 sample |
| Order | One transfer per channel: left, then right |
| TLAST | High on the last channel of a frame. More channels can be added without changing the interface |
| TVALID, TREADY | Standard handshake. TVALID never waits for TREADY, and TDATA and TLAST hold until accepted |
| Unused signals | TKEEP, TSTRB, TID, TDEST and TUSER are not implemented |

The two ends run at a fixed rate and cannot wait:

- **`i2s_rx`** holds one frame. If that frame has not been accepted when the next one arrives, the new frame is dropped whole, so left and right never swap, and RX_OVERRUN is set.
- **`i2s_tx`** loads one whole frame at each frame strobe. If none is ready, it sends silence and sets TX_UNDERRUN.
- **`axis_tap`** never lets the BPM branch stall the audio. If `bpm_detect` is not ready, that branch loses the sample.

Ports follow the project naming rules, for example `sAxisTdataIn`, `sAxisTreadyOut` and `mAxisTvalidOut`.

### Control bus (AXI4-Lite)

- 32-bit data and 16-bit byte addresses. Each block has a 4 KB region.
- `axil_decoder` connects the one master to all slaves. An address outside every region returns DECERR.
- An undefined register, a write to a read-only register, or a partial write (any WSTRB bit low) returns SLVERR and changes nothing.
- Every slave uses one shared front end, `axil_regs`, so the protocol is implemented and tested once.

### Signal processing

**Volume.** A 32 x 25 multiply per channel. The gain comes from a 61-entry table and ramps with a one-pole smoother of 2^8 samples (5.3 ms). Mute ramps the same way.

**EQ.** Three biquads per channel in Direct Form I, all run by one time-shared multiply-accumulate engine.

| Band | Type | Frequency |
| --- | --- | --- |
| Bass | Low shelf, S = 1 | 100 Hz |
| Mid | Peaking, Q = 0.7 | 1 kHz |
| Treble | High shelf, S = 1 | 10 kHz |

- The table holds 3 bands x 25 steps x 5 coefficients: 375 words of 25 bits, which fits in one RAMB18.
- The largest coefficient at these frequencies is 2.22, inside the Q2.22 range of +/-4. A treble corner at or below 4 kHz would exceed it. The generator script fails if any coefficient is out of range.
- A setting change moves one 1 dB step at a time, and all five coefficients of a band change on the same frame.
- Custom coefficients are written to a staging area and take effect together on EQ_COMMIT. A small click is accepted when a custom set is loaded.

**Limiter.** A stereo-linked peak limiter with 64 samples (1.33 ms) of look-ahead.

- The target gain is threshold / peak when the larger channel exceeds the threshold, and 1.0 otherwise. A serial divider computes it, since a frame leaves ample time.
- The gain falls to its target within the look-ahead delay, then recovers exponentially at a rate set by a register.
- A final clamp at the threshold guarantees PR-17.

**Headroom.** Q5.26 gives 30.1 dB above full scale. With every band at +12 dB, the calculated worst-case output peak of the EQ is 19.6 dB above the input peak, so the table settings cannot saturate the EQ output. Simulation checks the points between the bands. Custom coefficients can saturate, and that sets OVERFLOW.

### BPM detection

1. Sum left and right, then low-pass at about 150 Hz to isolate kick and bass.
2. Add up the energy over 256 samples, giving an envelope at 187.6 Hz.
3. Keep only increases in energy, which mark beats.
4. Once per second, autocorrelate the last 8 s (1,500 values) over the lags for 70 to 180 BPM. This takes about 150,000 multiplies, or 1.5 ms at one per cycle.
5. Pick the strongest lag, refine it by interpolation, and smooth over several results.
6. Publish the BPM only when the peak is clearly above the average. Otherwise mark it invalid.

One lag step is 1.3 BPM at 120 BPM and 2.9 BPM at 180 BPM, so interpolation is required to meet PR-19. Music with weak or irregular beats will give no result or a half- or double-tempo result. This is a known limit of the method.

### Fixed-point formats

| Signal | Format | Notes |
| --- | --- | --- |
| Converter samples | 24-bit signed | I2S slots |
| Internal audio | 32-bit signed, Q5.26 | 30.1 dB of headroom, smallest step at -156 dBFS |
| Filter coefficients | 25-bit signed, Q2.22 | Range +/-4 |
| Gains | 25-bit signed, Q4.20 | Range +/-16 |

Rounding is round-half-up at every rounding point, and every narrowing saturates (PR-16).

### Module hierarchy

Xilinx primitives appear only in small modules of our own: `clk_gen`, `i2s_clk_out` and later `build_time`. They live in `fpga/design/rtl/` with the rest of the RTL, and `fpga/sim/run.py` skips them by name because GHDL has no Xilinx library. The core uses none of them, so it simulates in GHDL without vendor libraries.

```
receiver_top              board level: pins and wiring
├── clk_gen               MMCM and reset synchronizer
├── i2s_clk_out (x2)      ODDR outputs: MCLK, SCLK, LRCK; one for the DAC, one for the ADC
├── build_time            USR_ACCESSE2: build timestamp (milestone 3)
└── receiver_core         vendor-free; system simulation target
    ├── audio_timebase    clock-phase counters, frame strobe, I2S bit enables
    ├── i2s_rx            serial audio to AXI4-Stream
    ├── test_tone         1 kHz sine source
    ├── input_select      I2S input or test tone
    ├── axis_tap          copies the stream to bpm_detect
    ├── axis_volume       gain table, smoother, mute
    ├── axis_biquad       three-band EQ, coefficient ROM
    ├── axis_limiter      look-ahead peak limiter
    ├── i2s_tx            AXI4-Stream to serial audio
    ├── bpm_detect        envelope, autocorrelation, peak pick
    ├── seg7_driver       BPM, settings and revision display
    ├── control_hub       command arbiter and the only AXI4-Lite master
    │   ├── button_input      debounce and hold-to-repeat
    │   └── uart_cmd          text command parser, with uart_rx and uart_tx
    ├── axil_decoder      one master to all slaves
    └── system_regs       identity, status and error flags
```

Shared building blocks: `sync_2ff`, `debounce`, `mac_32x25`, `axil_regs`.

Packages: `receiver_pkg` (types, formats, rounding and saturation), `receiver_regs_pkg` (addresses and fields), `receiver_version_pkg` (FPGA_REV) and `dsp_tables_pkg` (generated volume and EQ tables).

### Design rules

- All RTL and testbenches follow `fpga/docs/design_practices.md`.
- All module-to-module data uses AXI4-Stream, and all settings use AXI4-Lite. The exceptions are the timebase strobes, the bypass and test-tone selects, status flags, and external pins (I2S, buttons, UART, display, LEDs, switches).
- Every asynchronous input passes through `sync_2ff`: ADC data is the exception, because the FPGA generates its clock and samples it mid-bit.
- No latches, no gated clocks, and no clocks generated in logic other than the I2S outputs.

### Resource estimate

| Block | DSP slices | RAMB36 |
| --- | --- | --- |
| Volume | 2 | 0 |
| EQ | 2 | 0.5 |
| Limiter | 4 | 0 |
| BPM detection | 4 | 1 |
| Test tone | 0 | 0.5 |
| Total | About 12 of 90 (13%) | About 2 of 50 (4%) |

These are estimates, to be replaced by Vivado reports.

## Control

### Buttons

| Action | Result |
| --- | --- |
| Press BTNU | Volume up by 1 dB |
| Press BTND | Volume down by 1 dB |
| Hold BTNU or BTND | After 0.5 s, repeats 10 times per second |
| Press BTNC | Toggles mute |

Bass, mid and treble are set over the UART.

### UART

115,200 baud, 8N1, through the Basys 3 USB port. Commands are plain text ended by a carriage return or line feed, so any terminal program works. Numbers are hexadecimal.

| Command | Reply | Action |
| --- | --- | --- |
| `R aaaa` | `dddddddd` | Read the register at address aaaa |
| `W aaaa dddddddd` | `OK` | Write the register at address aaaa |
| Anything else | `ERR` | No effect |

A bus error also returns `ERR`.

### Register map

| Address | Name | Access | Reset | Description |
| --- | --- | --- | --- | --- |
| 0x0000 | ID | R | 0x52435652 | "RCVR" |
| 0x0004 | FPGA_REV | R | | [31:24] major, [23:16] minor, [15:0] patch |
| 0x0008 | GIT_HASH | R | | [31:4] 7-digit commit hash, [0] built from uncommitted changes |
| 0x000C | BUILD_TIME | R | | Vivado USR_ACCESSE2 timestamp |
| 0x0010 | STATUS | R | | See below |
| 0x0014 | STATUS_CLEAR | W | | Write 1 to a sticky STATUS bit to clear it |
| 0x0018 | SCRATCH | R/W | 0 | Bus test, no effect |
| 0x1000 | VOL_STEP | R/W | 21 | 0 = mute, 1 to 61 = -60 dB to 0 dB. Reset is -40 dB |
| 0x1004 | VOL_MUTE | R/W | 0 | 1 = mute, keeping VOL_STEP |
| 0x2000 | EQ_BASS | R/W | 0 | Signed, -12 to +12 dB |
| 0x2004 | EQ_MID | R/W | 0 | Signed, -12 to +12 dB |
| 0x2008 | EQ_TREBLE | R/W | 0 | Signed, -12 to +12 dB |
| 0x200C | EQ_MODE | R/W | 0 | 0 = table, 1 = custom, 2 = EQ off |
| 0x2010 | EQ_COMMIT | W | | Write 1 to apply the custom coefficients |
| 0x2040-0x2078 | EQ_COEF | R/W | 0 | 15 custom coefficients, Q2.22: b0, b1, b2, a1, a2 for each band |
| 0x3000 | LIM_THRESH | R/W | 0x02D4EFBD | Q5.26, above 0 and at most 1.0. Reset is -3 dBFS |
| 0x3004 | LIM_RELEASE | R/W | 13 | Recovery time constant of 2^n samples; 13 is about 170 ms |
| 0x3008 | LIM_GAIN | R | | Current limiter gain, Q4.20 |
| 0x4000 | BPM_RESULT | R | 0 | [31] valid, [15:0] BPM in unsigned Q8.8 |
| 0x4004 | BPM_ENABLE | R/W | 1 | 0 stops detection |
| 0x5000 | DISP_MODE | R/W | 0 | 0 = BPM, 1 = volume |
| 0x5004 | DISP_MESSAGE | W | | Setting number and value to show for 2 s, written by `control_hub` |

Values outside a register's range are clamped to the nearest legal value. Fixed-point values are right-aligned and sign-extended to 32 bits.

| STATUS bit | Name | Type |
| --- | --- | --- |
| 0 | READY | Live |
| 1 | MUTED | Live |
| 2 | LIMITING | Live |
| 3 | BYPASS | Live |
| 4 | TEST_TONE | Live |
| 8 | RX_OVERRUN | Sticky |
| 9 | TX_UNDERRUN | Sticky |
| 10 | OVERFLOW | Sticky |

## Hardware and interconnect

| Port | Connects to | Signals |
| --- | --- | --- |
| JA | Pmod I2S2 | Pins 1-4: DAC (MCLK, LRCK, SCLK, SDIN). Pins 7-10: ADC (MCLK, LRCK, SCLK, SDOUT) |
| JB, JC, JXADC | Unused | JC is reserved for a second Pmod I2S2 |

| Switch | Function |
| --- | --- |
| SW0 | Test tone |
| SW1 | Bypass (bench use only) |

- **Pmod jumper:** set JP1 on the Pmod I2S2 to SLV, so the ADC runs from the FPGA's clocks.
- **Input level:** the CS5343 clips at about 1.87 Vpp (0.66 Vrms) on a 3.3 V supply. If a source clips, lower its output level. Sources with a fixed 2 Vrms output need a resistive pad in front of the input.
- **Speaker outputs:** the TPA3116D2 drives both speaker terminals. Never connect either one to ground, including through an oscilloscope ground clip.
- **Power:** the amplifier has its own supply. Never connect it to a Basys 3 supply pin. The grounds meet at the audio cable.
- **Power order:** turn the amplifier on last and off first, because loading a bitstream interrupts the audio clocks.
- **Gain setting:** set the amplifier board's gain or volume so that a full-scale test tone at the limiter threshold stays below amplifier clipping and the speakers' rated power.

### Startup

1. The MMCM locks and reset is released, with the output muted.
2. The I2S clocks run for 100 ms while the converters settle.
3. READY is set, and the volume ramps up to its default of -40 dB.

### Adding a digital input later

S/PDIF and many Bluetooth modules bring their own clock, which never matches the FPGA's exactly. A FIFO alone eventually overflows or runs dry. A digital input will therefore end in an asynchronous sample-rate converter with an AXI4-Stream output, connected to `input_select`. Everything after that point stays in the existing clock domain and needs no change.

## Repository and build

```
├── docs/                     Requirements, architecture, bench reports
└── fpga/
    ├── design/
    │   ├── rtl/              Our own VHDL-2008 modules and packages
    │   ├── ip/               RTL and IP pulled in from vendors or other internal projects
    │   └── constraints/      Pin, timing and bitstream constraints (.xdc)
    ├── sim/                  VUnit run.py
    │   ├── tb/               Testbenches, one per module, plus the system test
    │   └── model/            Python reference and table generator
    ├── build/                Vivado build scripts
    │   └── out/              Generated output (ignored)
    └── docs/                 FPGA design notes
```

- `vivado -mode batch -source fpga/build/build.tcl` runs a non-project build and writes timing, utilization, CDC and DRC reports beside the bitstream. It applies the VR-07 checks and leaves no bitstream if one fails.
- `fpga/sim/model/` will generate `dsp_tables_pkg.vhd`. The generated package is committed, so synthesis needs no Python.
- FPGA_REV follows semantic versioning. **Major:** a register map change that breaks existing UART scripts. **Minor:** new features or registers. **Patch:** any other change. Each release is tagged `fpga-vMAJOR.MINOR.PATCH`.

## Verification plan

1. **Unit testbenches** in VUnit with GHDL. VUnit's AXI4-Stream, AXI4-Lite and UART verification components drive the interfaces, apply random stalls and check the protocol.
2. **Reference model** in Python. It generates the volume and EQ tables and computes expected EQ and limiter outputs in floating point from the same quantized coefficients.
3. **System simulation** of `receiver_core`, with I2S and UART models around it.
4. **Static checks** from the Vivado reports, gated by VR-07.
5. **Bench measurements** with a USB audio interface and Room EQ Wizard, first at line out and then at the speaker terminals. Speaker-terminal measurements need a differential input or probe.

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

**Do not connect the amplifier and speakers until milestone 4 is complete.** Milestone 2 has no volume control, and there is no limiter until milestone 4. Listen at line out through headphones or a separate amplifier with its own volume control.

## Risks

| Risk | Impact | Mitigation |
| --- | --- | --- |
| BPM results are wrong on real music | Medium | Built last and isolated from the audio path; confidence check; prototype in Python before writing RTL |
| Speaker or amplifier damage from excess level | High | Limiter, low default volume, mute at startup, milestone order |
| Ground-loop hum between source, FPGA and amplifier | Medium | Battery-powered source or an isolation transformer in the audio line |
| MMCM jitter raises converter noise | Low | Integer MMCM settings; measure in milestone 2 |
| Class-D switching noise couples into the line input | Medium | Keep amplifier wiring and supply away from the Pmod and input cable |

## Open items

- [ ] Amplifier board: supply voltage and gain setting. Needed for the limiter threshold.
- [ ] Speakers: impedance and rated power. Needed for the limiter threshold.
- [ ] Converters: confirm in the Cirrus Logic data sheets that the CS4344 needs at most 20 ns of setup and hold, and that the CS5343 drives SDOUT within 91 ns of SCLK falling. `receiver_timing.xdc` depends on both.

### Sources

- [Basys 3 reference manual](https://reference.digilentinc.com/basys3/refmanual) (Digilent)
- [Pmod I2S2 reference manual](https://reference.digilentinc.com/pmod/pmodi2s2/reference-manual) (Digilent)
- TI TPA3116D2 data sheet
- Arm IHI 0022 (AMBA AXI) and IHI 0051 (AMBA AXI4-Stream) specifications
- AMD UG472, 7 Series FPGAs Clocking Resources, and DS181, Artix-7 data sheet
- Robert Bristow-Johnson, "Cookbook formulae for audio EQ biquad filter coefficients"
