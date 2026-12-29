-- EXPLAINED(human) c14
-- i2s_rx_tb tests that i2s_rx functions as an i2s receive core and its output aligns with axi stream protocol
-- it uses an audio_timebase component, a i2s_rx component as the DUT, and an axi_stream_protocol_checker component
-- constrained random test vectors to simulate 24 bit adc input are generated and sent through the i2s_rx module, and the expected output is checked
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;

library vunit_lib;
context vunit_lib.vunit_context;
use vunit_lib.axi_stream_pkg.all;
use vunit_lib.axi_stream_protocol_checker;

use work.receiver_pkg.all;

entity i2s_rx_tb is
  generic (
    runner_cfg : string
  );
end entity i2s_rx_tb;

architecture i2s_rx_tb of i2s_rx_tb is

  component audio_timebase is
    port (
      clkIn          : in  std_logic;
      rstIn          : in  std_logic;
      mclkOut        : out std_logic;
      sclkOut        : out std_logic;
      lrckOut        : out std_logic;
      frameStrobeOut : out std_logic;
      sclkFallEnOut  : out std_logic;
      sclkRiseEnOut  : out std_logic;
      bitIdxOut      : out unsigned(4 downto 0)
    );
  end component audio_timebase;

  component i2s_rx is
    port (
      clkIn          : in  std_logic;
      rstIn          : in  std_logic;
      lrckIn         : in  std_logic;
      sclkRiseEnIn   : in  std_logic;
      bitIdxIn       : in  unsigned(4 downto 0);
      sdataIn        : in  std_logic;
      mAxisTdataOut  : out std_logic_vector(AUDIO_WIDTH - 1 downto 0);
      mAxisTvalidOut : out std_logic;
      mAxisTlastOut  : out std_logic;
      mAxisTreadyIn  : in  std_logic;
      overrunOut     : out std_logic
    );
  end component i2s_rx;

  component axi_stream_protocol_checker is
    generic (
      protocol_checker : axi_stream_protocol_checker_t
    );
    port (
      aclk     : in std_logic;
      areset_n : in std_logic;
      tvalid   : in std_logic;
      tready   : in std_logic;
      tdata    : in std_logic_vector(AUDIO_WIDTH - 1 downto 0);
      tlast    : in std_logic
    );
  end component axi_stream_protocol_checker;

  type sampleArray is array (natural range <>) of convSample;

  constant CLK_PERIOD : time        := 10 ns;
  constant ADC_DELAY  : time        := 60 ns;
  constant TIMEOUT    : time        := 10 ms;
  constant MAX_STALL  : real        := 1000.0;
  constant SEED_1     : positive    := 1;
  constant SEED_2     : positive    := 2;
  constant CORNERS    : sampleArray := (x"800000", x"7FFFFF", x"FFFFFF", x"000001");
  constant CHECKER    : axi_stream_protocol_checker_t :=
    new_axi_stream_protocol_checker(data_length => AUDIO_WIDTH, max_waits => 4 * FRAME_CYCLES);

  signal clk          : std_logic := '0';
  signal rst          : std_logic := '1';
  signal rstN         : std_logic;
  signal sclk         : std_logic;
  signal lrck         : std_logic;
  signal sclkRiseEn   : std_logic;
  signal bitIdx       : unsigned(4 downto 0);
  signal sdata        : std_logic := 'X';
  signal tdata        : std_logic_vector(AUDIO_WIDTH - 1 downto 0);
  signal tvalid       : std_logic;
  signal tlast        : std_logic;
  signal tready       : std_logic := '0';
  signal overrun      : std_logic;
  signal overrunCount : natural := 0;

  -- EXPLAINED(human) c15
  -- testSample generates constrained random test smples as well as select corner cases to simulate adc generated samples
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

  clk          <= not clk after CLK_PERIOD / 2;
  rstN         <= not rst;
  overrunCount <= overrunCount + 1 when rising_edge(clk) and overrun = '1';

  test_runner_watchdog(runner, TIMEOUT);

  -- EXPLAINED(human) c16
  -- this instance of audio_timebase is necessary for i2s_rx to function correctly during testing
  -- it is needed so that i2s_rx functions correctly, as well as the adcProc that relys on the bit clock sclk
  timebase : audio_timebase
    port map (
      clkIn          => clk,
      rstIn          => rst,
      mclkOut        => open,
      sclkOut        => sclk,
      lrckOut        => lrck,
      frameStrobeOut => open,
      sclkFallEnOut  => open,
      sclkRiseEnOut  => sclkRiseEn,
      bitIdxOut      => bitIdx
    );

  -- EXPLAINED(human) c17
  -- this instance of i2s_rx is the dut for this unit test bench
  dut : i2s_rx
    port map (
      clkIn          => clk,
      rstIn          => rst,
      lrckIn         => lrck,
      sclkRiseEnIn   => sclkRiseEn,
      bitIdxIn       => bitIdx,
      sdataIn        => sdata,
      mAxisTdataOut  => tdata,
      mAxisTvalidOut => tvalid,
      mAxisTlastOut  => tlast,
      mAxisTreadyIn  => tready,
      overrunOut     => overrun
    );

  -- EXPLAINED(human) c18
  -- this instance of axi_stream_protocol_checker is used to verify the signals generated by i2s_rx that are intended to be used in an axi stream are complaint with axi stream protocol
  streamChecker : axi_stream_protocol_checker
    generic map (
      protocol_checker => CHECKER
    )
    port map (
      aclk     => clk,
      areset_n => rstN,
      tvalid   => tvalid,
      tready   => tready,
      tdata    => tdata,
      tlast    => tlast
    );

  -- EXPLAINED(human) c19
  -- adcProc sends a new bit from a test sample data packet to sdata after ADC_DELAY and keeps track of bit location of a sample as well as sample number
  -- this is the process that simiulates the serial adc input to i2s_rx sdataIn
  adcProc : process (sclk, lrck)
    variable slotVar : integer := -1;
    variable bitVar  : natural := 0;
  begin
    if rising_edge(lrck) or falling_edge(lrck) then
      slotVar := slotVar + 1;
      bitVar  := 0;
    elsif falling_edge(sclk) then
      bitVar := bitVar + 1;
    end if;
    if falling_edge(sclk) then
      if bitVar >= 1 and bitVar <= CONV_WIDTH then
        sdata <= 'X', testSample(slotVar)(CONV_WIDTH - bitVar) after ADC_DELAY;
      else
        sdata <= 'X';
      end if;
    end if;
  end process adcProc;

  -- EXPLAINED(human) c20
  -- tests:
  -- alwaysReady tests normal functionality using checkTransfer
  -- randomStalls tests normal data flow is accepted even when the MAX_STALL is applied for a transfer
  -- acceptOnLastCycle test that data is accepted after a stall
  -- overrun tests that the overrun flag is functioning properly and counting how many overrun flags are generated
  -- resetWhileValid tests the reset function of i2s_rx from power on as well as while running
  mainProc : process
    variable seed1Var  : positive := SEED_1;
    variable seed2Var  : positive := SEED_2;
    variable randomVar : real;

    -- EXPLAINED(human) c21
    -- procedure checkTransfer is used to ensure that the 32 bit test packet in tdata is equivalent to the 24 bit test packet it came from
    -- before it makes that comparison it ensures that TVALID does not wait for TREADY, and TDATA and TLAST hold until they are accepted into next step of dsp chain
    procedure checkTransfer(slot : natural; stallCycles : natural := 0) is
      constant AT_SLOT : string := " at slot " & integer'image(slot);
    begin
      for i in 1 to stallCycles loop
        wait until rising_edge(clk) and tvalid = '1';
      end loop;
      tready <= '1';
      wait until rising_edge(clk) and tvalid = '1';
      check_equal(tdata, std_logic_vector(convToAudio(testSample(slot))), "tdata" & AT_SLOT);
      check_equal(tlast = '1', slot mod 2 = 1, "tlast" & AT_SLOT);
      tready <= '0';
    end procedure checkTransfer;

  begin
    test_runner_setup(runner, runner_cfg);
    info("random seeds " & integer'image(SEED_1) & " and " & integer'image(SEED_2));
    while test_suite loop
      wait until rising_edge(clk);
      rst <= '0';
      if run("alwaysReady") then
        for slot in 0 to 15 loop
          checkTransfer(slot);
        end loop;
        wait for 2 * CLK_PERIOD;
        check_equal(overrunCount, 0, "overrunCount");
      elsif run("randomStalls") then
        for slot in 0 to 39 loop
          uniform(seed1Var, seed2Var, randomVar);
          checkTransfer(slot, integer(randomVar * MAX_STALL));
        end loop;
        wait for 2 * CLK_PERIOD;
        check_equal(overrunCount, 0, "overrunCount");
      elsif run("acceptOnLastCycle") then
        checkTransfer(0);
        checkTransfer(1, FRAME_CYCLES - 2);
        checkTransfer(2);
        checkTransfer(3);
        wait for 2 * CLK_PERIOD;
        check_equal(overrunCount, 0, "overrunCount");
      elsif run("overrun") then
        checkTransfer(0);
        checkTransfer(1, FRAME_CYCLES - 1);
        wait for 2 * CLK_PERIOD;
        check_equal(overrunCount, 1, "overrunCount after one dropped frame");
        checkTransfer(4, 2 * FRAME_CYCLES - 1);
        checkTransfer(5);
        wait for 2 * CLK_PERIOD;
        check_equal(overrunCount, 3, "overrunCount after three dropped frames");
        checkTransfer(10);
        checkTransfer(11);
      elsif run("resetWhileValid") then
        wait until rising_edge(clk) and tvalid = '1';
        rst    <= '1';
        tready <= '1';
        wait until rising_edge(clk);
        tready <= '0';
        wait for CLK_PERIOD / 4;
        check_equal(tvalid, '0', "tvalid after reset");
        wait until rising_edge(clk);
        rst <= '0';
        checkTransfer(2);
        checkTransfer(3);
        wait for 2 * CLK_PERIOD;
        check_equal(overrunCount, 0, "overrunCount");
      end if;
    end loop;
    test_runner_cleanup(runner);
  end process mainProc;

end architecture i2s_rx_tb;
