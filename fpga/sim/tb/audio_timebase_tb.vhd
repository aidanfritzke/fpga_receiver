-- EXPLAINED(human) c06
--
-- audio_timebase_tb tests that audio_timebase correctly holds clock-phase counters, frame strobe, I2S bit enables
--
-- data flows from this unit test vhdl test bench through the single module audio_timebase DUT and results are checked here
-- the tb drives the clk and rst into the dut, and checks what the dut outputs to  mclk sclk lrck sclkFallEn sclkRiseEn bitIdx and frameStrobe
--
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library vunit_lib;
context vunit_lib.vunit_context;

use work.receiver_pkg.all;

entity audio_timebase_tb is
  generic (
    runner_cfg : string
  );
end entity audio_timebase_tb;

architecture audio_timebase_tb of audio_timebase_tb is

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

  constant CLK_PERIOD  : time     := 10 ns;
  constant MCLK_CYCLES : positive := 8;
  constant SCLK_CYCLES : positive := 32;
  constant SLOT_BITS   : positive := 32;

  signal clk         : std_logic := '0';
  signal rst         : std_logic := '1';
  signal mclk        : std_logic;
  signal sclk        : std_logic;
  signal lrck        : std_logic;
  signal frameStrobe : std_logic;
  signal sclkFallEn  : std_logic;
  signal sclkRiseEn  : std_logic;
  signal bitIdx      : unsigned(4 downto 0);

begin

  clk <= not clk after CLK_PERIOD / 2;

  -- EXPLAINED(human) c07
  -- dut is audio_timebase.vhd
  -- this instance provides the design under test for audio_timebase_tb
  dut : audio_timebase
    port map (
      clkIn          => clk,
      rstIn          => rst,
      mclkOut        => mclk,
      sclkOut        => sclk,
      lrckOut        => lrck,
      frameStrobeOut => frameStrobe,
      sclkFallEnOut  => sclkFallEn,
      sclkRiseEnOut  => sclkRiseEn,
      bitIdxOut      => bitIdx
    );

  -- EXPLAINED(human) c08
  -- 
  -- mainProc holds the test runner setup:
  --
  -- the test runner setup runs three tests:
  -- resetState which uses checkPhase while reset is high
  -- twoFrames which uses releaseAndFollow for two frames of data after reset goes low
  -- resetMidFrame which uses releaseAndFollow(n) to check n cycles before a reset, and then both procedures after the reset
  --
  -- and two procedures:
  --
  -- procedure checkPhase checks to see that the following values are acting as expected:
  --  mclkOut, sclkOut, lrckOut are high when the relevant bit at *_BIT in phaseR is high
  --    this generates three different clocks based on the one input clock, that are controlled via constants
  --  sclkFallEnOut, sclkRiseEnOut track the rising and falling edge of sclk
  --    this is the i2s bit enables
  --  bitIdxOut is = LRCK_BIT - 1 (9) downto SCLK_BIT + 1 (5) in phaseR
  --    bitIdxOut is a 5 bit vector that tells the i2s receiver and transmitter how which data bit is crossing the wire. it increments once per SCLK period
  --  frameStrobeOut goes high when nextPhaseVar overflows
  -- 
  -- procedure releaseAndFollow uses checkPhase to check the state of mclk sclk lrck sclkFallEn sclkRiseEn bitIdx and frameStrobe after reset
  --
  mainProc : process

    -- EXPLAINED(human) c09
    -- checkPhase tests when each of mclk sclk lrck sclkFallEn sclkRiseEn and frameStrobe are high to see if the phase is correct. bitIdx is checked that its 5 bit value is what is expected
    procedure checkPhase(phase : natural) is
      constant AT_PHASE : string := " at phase " & integer'image(phase);
    begin
      check_equal(mclk = '1', phase mod MCLK_CYCLES >= MCLK_CYCLES / 2, "mclk" & AT_PHASE);
      check_equal(sclk = '1', phase mod SCLK_CYCLES >= SCLK_CYCLES / 2, "sclk" & AT_PHASE);
      check_equal(lrck = '1', phase >= FRAME_CYCLES / 2, "lrck" & AT_PHASE);
      check_equal(frameStrobe = '1', phase = 0, "frameStrobe" & AT_PHASE);
      check_equal(sclkFallEn = '1', phase mod SCLK_CYCLES = 0, "sclkFallEn" & AT_PHASE);
      check_equal(sclkRiseEn = '1', phase mod SCLK_CYCLES = SCLK_CYCLES / 2, "sclkRiseEn" & AT_PHASE);
      check_equal(bitIdx, (phase / SCLK_CYCLES) mod SLOT_BITS, "bitIdx" & AT_PHASE);
    end procedure checkPhase;

    -- EXPLAINED(human) c10
    -- releaseAndFollow uses checkPhase to test behavior after reset goes low
    procedure releaseAndFollow(cycles : positive) is
    begin
      rst <= '0';
      for i in 0 to cycles - 1 loop
        wait until rising_edge(clk);
        wait for CLK_PERIOD / 4;
        checkPhase(i mod FRAME_CYCLES);
      end loop;
    end procedure releaseAndFollow;

  begin
    test_runner_setup(runner, runner_cfg);
    while test_suite loop
      if run("resetState") then
        wait until rising_edge(clk);
        wait for CLK_PERIOD / 4;
        checkPhase(FRAME_CYCLES - 1);
      elsif run("twoFrames") then
        wait until rising_edge(clk);
        releaseAndFollow(2 * FRAME_CYCLES + 1);
      elsif run("resetMidFrame") then
        wait until rising_edge(clk);
        releaseAndFollow(700);
        rst <= '1';
        wait until rising_edge(clk);
        wait for CLK_PERIOD / 4;
        checkPhase(FRAME_CYCLES - 1);
        releaseAndFollow(FRAME_CYCLES + 1);
      end if;
    end loop;
    test_runner_cleanup(runner);
  end process mainProc;

end architecture audio_timebase_tb;
