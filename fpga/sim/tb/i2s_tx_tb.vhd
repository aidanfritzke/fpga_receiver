-- EXPLAINED(human) c25
-- i2s_tx_tb tests that i2s_tx functions as an i2s transmit core and its input aligns with axi stream protocol
-- it uses an audio_timebase component, a i2s_tx component as the DUT, and an axi_stream_protocol_checker component
-- constrained random test vectors to simulate 32 bit audio samples from dsp chain are generated and sent through the i2s_tx module, and the expected output is checked
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;

library vunit_lib;
context vunit_lib.vunit_context;
use vunit_lib.axi_stream_pkg.all;
use vunit_lib.axi_stream_protocol_checker;

use work.receiver_pkg.all;

entity i2s_tx_tb is
  generic (
    runner_cfg : string
  );
end entity i2s_tx_tb;

architecture i2s_tx_tb of i2s_tx_tb is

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

  component i2s_tx is
    port (
      clkIn          : in  std_logic;
      rstIn          : in  std_logic;
      frameStrobeIn  : in  std_logic;
      sclkFallEnIn   : in  std_logic;
      sAxisTdataIn   : in  std_logic_vector(AUDIO_WIDTH - 1 downto 0);
      sAxisTvalidIn  : in  std_logic;
      sAxisTlastIn   : in  std_logic;
      sAxisTreadyOut : out std_logic;
      sdataOut       : out std_logic;
      underrunOut    : out std_logic;
      overflowOut    : out std_logic
    );
  end component i2s_tx;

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

  type narrowCase is record
    audio    : audioWord;
    conv     : convSample;
    overflow : natural;
  end record;

  type narrowCaseArray is array (natural range <>) of narrowCase;

  constant CLK_PERIOD : time        := 10 ns;
  constant DAC_SETUP  : time        := 20 ns;
  constant DAC_HOLD   : time        := 20 ns;
  constant TIMEOUT    : time        := 10 ms;
  constant MAX_STALL  : real        := 1000.0;
  constant SEED_1     : positive    := 1;
  constant SEED_2     : positive    := 2;
  constant SILENCE    : convSample  := (others => '0');
  constant CORNERS    : sampleArray := (x"800000", x"7FFFFF", x"FFFFFF", x"000001");
  constant CHECKER    : axi_stream_protocol_checker_t :=
    new_axi_stream_protocol_checker(data_length => AUDIO_WIDTH, max_waits => 4 * FRAME_CYCLES);

  constant NARROW_CASES : narrowCaseArray := (
    (x"00000003", x"000000", 0),
    (x"00000004", x"000001", 0),
    (x"FFFFFFFC", x"000000", 0),
    (x"FFFFFFFB", x"FFFFFF", 0),
    (x"03FFFFFB", x"7FFFFF", 0),
    (x"03FFFFFC", x"7FFFFF", 1),
    (x"FBFFFFFC", x"800000", 0),
    (x"FBFFFFFB", x"800000", 1),
    (x"7FFFFFFF", x"7FFFFF", 1),
    (x"80000000", x"800000", 1)
  );

  signal clk           : std_logic := '0';
  signal rst           : std_logic := '1';
  signal rstN          : std_logic;
  signal sclk          : std_logic;
  signal sclkLate      : std_logic;
  signal lrck          : std_logic;
  signal frameStrobe   : std_logic;
  signal sclkFallEn    : std_logic;
  signal tdata         : std_logic_vector(AUDIO_WIDTH - 1 downto 0) := (others => 'X');
  signal tvalid        : std_logic := '0';
  signal tlast         : std_logic := 'X';
  signal tready        : std_logic;
  signal sdata         : std_logic;
  signal underrun      : std_logic;
  signal overflow      : std_logic;
  signal underrunCount : natural := 0;
  signal overflowCount : natural := 0;
  signal dacSamples    : sampleArray(0 to 63);
  signal dacCount      : natural := 0;

  -- EXPLAINED(human) c26
  -- testSample generates constrained random test smples as well as select corner cases to simulate dsp generated 24 bit samples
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

  clk           <= not clk after CLK_PERIOD / 2;
  rstN          <= not rst;
  sclkLate      <= transport sclk after DAC_HOLD;
  underrunCount <= underrunCount + 1 when rising_edge(clk) and underrun = '1';
  overflowCount <= overflowCount + 1 when rising_edge(clk) and overflow = '1';

  test_runner_watchdog(runner, TIMEOUT);

  -- EXPLAINED(human) c27
  -- this instance of audio_timebase is necessary for i2s_tx to function correctly during testing
  -- also dacProc relys on the bit clock sclk
  timebase : audio_timebase
    port map (
      clkIn          => clk,
      rstIn          => rst,
      mclkOut        => open,
      sclkOut        => sclk,
      lrckOut        => lrck,
      frameStrobeOut => frameStrobe,
      sclkFallEnOut  => sclkFallEn,
      sclkRiseEnOut  => open,
      bitIdxOut      => open
    );

  -- EXPLAINED(human) c28
  -- this instance of i2s_tx is the dut for this unit test bench
  dut : i2s_tx
    port map (
      clkIn          => clk,
      rstIn          => rst,
      frameStrobeIn  => frameStrobe,
      sclkFallEnIn   => sclkFallEn,
      sAxisTdataIn   => tdata,
      sAxisTvalidIn  => tvalid,
      sAxisTlastIn   => tlast,
      sAxisTreadyOut => tready,
      sdataOut       => sdata,
      underrunOut    => underrun,
      overflowOut    => overflow
    );

  -- EXPLAINED(human) c29
  -- this instance of axi_stream_protocol_checker is used to verify the axi signals generated by the sendTransfer function (simulating the output of the design's dsp chain) 
  -- that are intended to be used in an axi stream and be used in i2s_tx are complaint with axi stream protocol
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

  -- EXPLAINED(human) c30
  -- dacProc simulates the dac receiving a 24 bit audio sample from i2s_tx
  -- it checks that sdata abides by the setup and hold time required of the minimum CS4344 times per the datasheet
  dacProc : process (sclkLate, lrck)
    variable bitVar    : natural := 0;
    variable sampleVar : convSample;
  begin
    if rising_edge(lrck) or falling_edge(lrck) then
      bitVar := 0;
    end if;
    if rising_edge(sclkLate) then
      check(sdata'stable(DAC_SETUP + DAC_HOLD), "sdata changed too close to the rising edge of sclk");
      sampleVar := sampleVar(CONV_WIDTH - 2 downto 0) & sdata;
      if bitVar = CONV_WIDTH then
        dacSamples(dacCount) <= sampleVar;
        dacCount             <= dacCount + 1;
      end if;
      bitVar := bitVar + 1;
    end if;
  end process dacProc;

  -- EXPLAINED(human) c31
  -- tests:
  -- alwaysValid tests normal functionality using sendTransfer and checkSlot
  -- randomStalls tests normal data flow is accepted even when the MAX_STALL is applied for a transfer
  -- frameBoundary tests normal data flow at frame boundaries
  -- underrun tests the underrun count after missing frames, partial frames, and full frames
  -- narrowing tests for overflow in the 32 bit to 24 bit conversion
  -- resetMidFrame tests the reset function of i2s_tx from power on as well as while running
  mainProc : process
    variable seed1Var    : positive := SEED_1;
    variable seed2Var    : positive := SEED_2;
    variable randomVar   : real;
    variable overflowVar : natural := 0;

    -- EXPLAINED(human) c32
    -- sendTransfer simulates a 32 bit audio word being sent into i2s_tx, and controls all of the necessary axi stream protocol signals
    procedure sendTransfer(data : audioWord; last : boolean; stallCycles : natural := 0) is
    begin
      for i in 1 to stallCycles loop
        wait until rising_edge(clk);
      end loop;
      tdata  <= std_logic_vector(data);
      tlast  <= '1' when last else '0';
      tvalid <= '1';
      wait until rising_edge(clk) and tready = '1';
      tdata  <= (others => 'X');
      tlast  <= 'X';
      tvalid <= '0';
    end procedure sendTransfer;

    -- EXPLAINED(human) c33
    -- checkSlot waits for an entire DAC sample to be generated based on the 32 bit audio sample injected into i2s_tx, and checks that it matches what is expected
    procedure checkSlot(slot : natural; expected : convSample) is
    begin
      if dacCount <= slot then
        wait until dacCount > slot;
      end if;
      check_equal(dacSamples(slot), expected, "DAC sample at slot " & integer'image(slot));
    end procedure checkSlot;

  begin
    test_runner_setup(runner, runner_cfg);
    info("random seeds " & integer'image(SEED_1) & " and " & integer'image(SEED_2));
    while test_suite loop
      wait until rising_edge(clk);
      rst <= '0';
      wait until rising_edge(clk);
      if run("alwaysValid") then
        for slot in 0 to 15 loop
          sendTransfer(convToAudio(testSample(slot)), slot mod 2 = 1);
        end loop;
        checkSlot(0, SILENCE);
        checkSlot(1, SILENCE);
        for slot in 0 to 15 loop
          checkSlot(slot + 2, testSample(slot));
        end loop;
        check_equal(underrunCount, 1, "underrunCount");
        check_equal(overflowCount, 0, "overflowCount");
      elsif run("randomStalls") then
        for slot in 0 to 39 loop
          uniform(seed1Var, seed2Var, randomVar);
          sendTransfer(convToAudio(testSample(slot)), slot mod 2 = 1, integer(randomVar * MAX_STALL));
        end loop;
        for slot in 0 to 39 loop
          checkSlot(slot + 2, testSample(slot));
        end loop;
        check_equal(underrunCount, 1, "underrunCount");
      elsif run("frameBoundary") then
        wait until rising_edge(clk) and frameStrobe = '1';
        sendTransfer(convToAudio(testSample(0)), false);
        sendTransfer(convToAudio(testSample(1)), true, FRAME_CYCLES - 3);
        sendTransfer(convToAudio(testSample(2)), false);
        sendTransfer(convToAudio(testSample(3)), true, FRAME_CYCLES - 2);
        checkSlot(2, testSample(0));
        checkSlot(3, testSample(1));
        checkSlot(4, SILENCE);
        checkSlot(5, SILENCE);
        checkSlot(6, testSample(2));
        checkSlot(7, testSample(3));
        check_equal(underrunCount, 2, "underrunCount");
      elsif run("underrun") then
        sendTransfer(convToAudio(testSample(0)), false);
        sendTransfer(convToAudio(testSample(1)), true);
        checkSlot(3, testSample(1));
        sendTransfer(convToAudio(testSample(2)), false);
        checkSlot(4, SILENCE);
        checkSlot(5, SILENCE);
        check_equal(underrunCount, 2, "underrunCount after a partial frame");
        sendTransfer(convToAudio(testSample(3)), true);
        checkSlot(6, testSample(2));
        checkSlot(7, testSample(3));
        for slot in 8 to 11 loop
          checkSlot(slot, SILENCE);
        end loop;
        check_equal(underrunCount, 4, "underrunCount after two missing frames");
      elsif run("narrowing") then
        for i in NARROW_CASES'range loop
          sendTransfer(NARROW_CASES(i).audio, i mod 2 = 1);
          overflowVar := overflowVar + NARROW_CASES(i).overflow;
          wait for 2 * CLK_PERIOD;
          check_equal(overflowCount, overflowVar, "overflowCount at case " & integer'image(i));
        end loop;
        for i in NARROW_CASES'range loop
          checkSlot(i + 2, NARROW_CASES(i).conv);
        end loop;
      elsif run("resetMidFrame") then
        for slot in 0 to 3 loop
          sendTransfer(convToAudio(testSample(slot)), slot mod 2 = 1);
        end loop;
        checkSlot(2, testSample(0));
        wait until rising_edge(clk);
        rst <= '1';
        wait until rising_edge(clk);
        wait for CLK_PERIOD / 4;
        check_equal(tready, '1', "tready after reset");
        wait until rising_edge(clk);
        rst <= '0';
        wait until rising_edge(clk);
        sendTransfer(convToAudio(testSample(4)), false);
        sendTransfer(convToAudio(testSample(5)), true);
        checkSlot(3, SILENCE);
        checkSlot(4, SILENCE);
        checkSlot(5, testSample(4));
        checkSlot(6, testSample(5));
      end if;
    end loop;
    test_runner_cleanup(runner);
  end process mainProc;

end architecture i2s_tx_tb;
