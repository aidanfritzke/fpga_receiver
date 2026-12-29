-- EXPLAINED(human) c38
-- receiver_core_tb (milestone 2) test that receiver_core stiches together the i2s_rx and i2s_tx blocks for audio passthrough aka loopback
-- a sample is generated in testSample, then send through the DUT and the output is checked to be bit exact to the input
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;

library vunit_lib;
context vunit_lib.vunit_context;

use work.receiver_pkg.all;

entity receiver_core_tb is
  generic (
    runner_cfg : string
  );
end entity receiver_core_tb;

architecture receiver_core_tb of receiver_core_tb is

  component receiver_core is
    port (
      clkIn         : in  std_logic;
      rstIn         : in  std_logic;
      mclkOut       : out std_logic;
      sclkOut       : out std_logic;
      lrckOut       : out std_logic;
      adcSdataIn    : in  std_logic;
      dacSdataOut   : out std_logic;
      rxOverrunOut  : out std_logic;
      txUnderrunOut : out std_logic;
      overflowOut   : out std_logic
    );
  end component receiver_core;

  type sampleArray is array (natural range <>) of convSample;

  constant CLK_PERIOD : time        := 10 ns;
  constant ADC_DELAY  : time        := 60 ns;
  constant DAC_SETUP  : time        := 20 ns;
  constant DAC_HOLD   : time        := 20 ns;
  constant TIMEOUT    : time        := 10 ms;
  constant SEED_1     : positive    := 1;
  constant SEED_2     : positive    := 2;
  constant SILENCE    : convSample  := (others => '0');
  constant CORNERS    : sampleArray := (x"800000", x"7FFFFF", x"FFFFFF", x"000001");

  signal clk            : std_logic := '0';
  signal rst            : std_logic := '1';
  signal sclk           : std_logic;
  signal sclkLate       : std_logic;
  signal lrck           : std_logic;
  signal adcSdata       : std_logic := 'X';
  signal dacSdata       : std_logic;
  signal rxOverrun      : std_logic;
  signal txUnderrun     : std_logic;
  signal overflow       : std_logic;
  signal rxOverrunCount : natural := 0;
  signal underrunCount  : natural := 0;
  signal overflowCount  : natural := 0;
  signal dacSample      : convSample;
  signal dacCount       : natural := 0;

  -- EXPLAINED(human) c39
  -- testSample generates constrained 24 bit random test smples as well as select corner cases to send in to the rx side
  -- this same 24 bit sample is also what is to be expected on the output of the tx side
  -- constrained random testing is used here to check for unexpected bugs across huge state spaces
  -- corner cases guarantee that known, high-risk boundary conditions are actually hit in testing
  function testSample(slot : natural) return convSample is
    variable seed1Var  : positive := SEED_1;
    variable seed2Var  : positive := SEED_2;
    variable randomVar : real;
  begin
    if slot < CORNERS'length then
      return CORNERS(slot);
    end if;
    for i in CORNERS'length to slot loop
      uniform(seed1Var, seed2Var, randomVar);
    end loop;
    return to_signed(integer(floor(randomVar * 2.0 ** CONV_WIDTH)) - 2 ** (CONV_WIDTH - 1), CONV_WIDTH);
  end function testSample;

begin

  clk            <= not clk after CLK_PERIOD / 2;
  sclkLate       <= transport sclk after DAC_HOLD;
  rxOverrunCount <= rxOverrunCount + 1 when rising_edge(clk) and rxOverrun = '1';
  underrunCount  <= underrunCount + 1 when rising_edge(clk) and txUnderrun = '1';
  overflowCount  <= overflowCount + 1 when rising_edge(clk) and overflow = '1';

  test_runner_watchdog(runner, TIMEOUT);

  -- EXPLAINED(human) c40
  -- this instance of receiver_core is the dut for this unit test bench
  dut : receiver_core
    port map (
      clkIn         => clk,
      rstIn         => rst,
      mclkOut       => open,
      sclkOut       => sclk,
      lrckOut       => lrck,
      adcSdataIn    => adcSdata,
      dacSdataOut   => dacSdata,
      rxOverrunOut  => rxOverrun,
      txUnderrunOut => txUnderrun,
      overflowOut   => overflow
    );

  -- EXPLAINED(human) c41
  -- adcProc sends a new bit from a test sample data packet to sdata after ADC_DELAY and keeps track of bit location of a sample as well as sample number
  -- this is the process that simulates the serial adc input adcSdata
  adcProc : process (sclk)
    variable lrckVar : std_logic := '1';
    variable slotVar : integer   := -1;
    variable bitVar  : natural   := CONV_WIDTH;
  begin
    if rising_edge(sclk) then
      bitVar := bitVar + 1;
      if lrck /= lrckVar then
        lrckVar := lrck;
        slotVar := slotVar + 1;
        bitVar  := 0;
      end if;
    elsif falling_edge(sclk) then
      if bitVar < CONV_WIDTH then
        adcSdata <= 'X', testSample(slotVar)(CONV_WIDTH - 1 - bitVar) after ADC_DELAY;
      else
        adcSdata <= 'X';
      end if;
    end if;
  end process adcProc;

  -- EXPLAINED(human) c42
  -- dacProc simulates the dac receiving a 24 bit audio sample from i2s_tx
  -- it checks that dacSdata abides by the setup and hold time required of the minimum CS4344 times per the datasheet
  dacProc : process (sclkLate)
    variable lrckVar   : std_logic := '1';
    variable bitVar    : natural   := CONV_WIDTH;
    variable sampleVar : convSample;
  begin
    if rising_edge(sclkLate) then
      check(dacSdata'stable(DAC_SETUP + DAC_HOLD), "dacSdata changed too close to the rising edge of sclk");
      bitVar := bitVar + 1;
      if lrck /= lrckVar then
        lrckVar := lrck;
        bitVar  := 0;
      end if;
      sampleVar := sampleVar(CONV_WIDTH - 2 downto 0) & dacSdata;
      if bitVar = CONV_WIDTH then
        dacSample <= sampleVar;
        dacCount  <= dacCount + 1;
      end if;
    end if;
  end process dacProc;

  -- EXPLAINED(human) c43
  -- tests:
  -- bitExact tests normal functionality of the milestone 2 loopback and that it is bit exact input to output
  -- resetMidFrame tests the reset function of receiver_core from power on as well as while running
  mainProc : process

    -- EXPLAINED(human) c44
    -- checkNextSlot waits for a sample to go through the rx/tx loopback chain, and checks that it matches what is expected
    procedure checkNextSlot(expected : convSample) is
    begin
      wait until dacCount'event;
      check_equal(dacSample, expected, "DAC sample " & integer'image(dacCount));
    end procedure checkNextSlot;

  begin
    test_runner_setup(runner, runner_cfg);
    info("random seeds " & integer'image(SEED_1) & " and " & integer'image(SEED_2));
    while test_suite loop
      wait until rising_edge(clk);
      rst <= '0';
      if run("bitExact") then
        checkNextSlot(SILENCE);
        checkNextSlot(SILENCE);
        for slot in 0 to 99 loop
          checkNextSlot(testSample(slot));
        end loop;
        check_equal(underrunCount, 1, "underrunCount");
        check_equal(rxOverrunCount, 0, "rxOverrunCount");
        check_equal(overflowCount, 0, "overflowCount");
      elsif run("resetMidFrame") then
        checkNextSlot(SILENCE);
        checkNextSlot(SILENCE);
        checkNextSlot(testSample(0));
        checkNextSlot(testSample(1));
        rst <= '1';
        wait for 3 * CLK_PERIOD;
        wait until rising_edge(clk);
        rst <= '0';
        checkNextSlot(SILENCE);
        checkNextSlot(SILENCE);
        checkNextSlot(testSample(4));
        checkNextSlot(testSample(5));
        check_equal(rxOverrunCount, 0, "rxOverrunCount");
      end if;
    end loop;
    test_runner_cleanup(runner);
  end process mainProc;

end architecture receiver_core_tb;
