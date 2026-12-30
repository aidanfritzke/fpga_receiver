"""FPGA regression (VR-02): every unit testbench, and later the system test.

Usage, from any directory:
    python fpga/sim/run.py            run every test
    python fpga/sim/run.py -p 4       run tests on 4 threads
    python fpga/sim/run.py "*receiver_pkg_tb*" -v
                                      run one testbench with full output
"""
# EXPLAINED(human) c02
# run.py uses vunit to run the VHDL testbenches written for each RTL module
# this script allows for automated regression testing
# vhdl_builtins and verification_components are vu libraries available to the testbenches
from pathlib import Path
from vunit import VUnit, VUnitCLI
SIM_DIR = Path(__file__).resolve().parent
RTL_DIR = SIM_DIR.parent / "design" / "rtl"
TB_DIR = SIM_DIR / "tb"
VENDOR_MODULES = {"clk_gen.vhd", "i2s_clk_out.vhd"}  # use Xilinx primitives, which GHDL does not have
cli = VUnitCLI()
cli.parser.set_defaults(output_path=str(SIM_DIR / "vunit_out"))
vu = VUnit.from_args(args=cli.parse_args(), compile_builtins=False)
vu.add_vhdl_builtins()
vu.add_verification_components()
lib = vu.add_library("receiver_lib")
lib.add_source_files([path for path in RTL_DIR.glob("*.vhd") if path.name not in VENDOR_MODULES])
lib.add_source_files(TB_DIR / "*.vhd", allow_empty=True)
vu.main()
