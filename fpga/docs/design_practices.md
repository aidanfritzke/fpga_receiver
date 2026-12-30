## 1.0 VSG Standards

VHDL-2008, numeric_std only.
Lowercase keywords, 2-space indents
One entity per file, with the file named after the entity.
One entity is one design module. (i.e. a UART, a FIFO, etc)
snake_case: file name, packages
Architecture names should mirror file name.
Testbench names should mirror the file name it is testing, with _tb at the end.
UPPER_SNAKE_CASE: constant
camelCase: signal, generic, type, variable, process, enumeration literals, ports, instance labels and record fields
camelCase name suffixes: In/Out on ports (last suffix if multiple apply), Var on variables, Proc on processes, R on signals that are registered
Synchronous, active-high resets for control registers, data registers have no reset.
Always declare components.
All of our own modules go in fpga/design/rtl/, including those that instantiate vendor primitives. fpga/design/ip/<vendor_name>/ is only for RTL or IP that we pull in from a vendor or another internal project.
Design for reuse. 
Follow good composable design practices. 
Use standardized interfaces. 

## 2.0 Standard Directory Structure:

```
└── fpga/
    ├── design/
    │   ├── rtl/              Designs VHDL-2008 modules and packages
    │   ├── ip/               RTL and IP pulled in from vendors or other internal projects
    │   └── constraints/      Pin, timing and bitstream constraints
    ├── sim/                  VUnit run.py
    │   ├── tb/               Testbenches, one unit test per module, plus a system test
    │   └── model/            Python reference and table generator
    ├── build/                Vivado build scripts (.tcl, .bat)
    │   └── out/              Generated output (ignored)
    └── docs/                 FPGA design notes, relevant datasheets, references, etc.
```
