-- EXPLAINED(human) c04
--
--  audio_timebase.vhd holds clock-phase counters, frame strobe, I2S bit enables
--  it takes in the system clock and its reset and uses a counter to generate the clocks and clock enables used to control peripherals
--  it also generates a frame strobe that counts every 2^11 clocks (11 = PHASE_WIDTH - 1 downto 0 bits)
--
--  Each channel's sample is sent in a slot of 32 SCLK periods. This design uses 24 of those 32 bits for data, sent most significant bit first. 
--  The transmitter must know which bit of the sample to put on the wire at each SCLK period. The receiver must know which bit of the sample it is reading.
-- 

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.receiver_pkg.all;

entity audio_timebase is
  port (
    clkIn          : in  std_logic;
    rstIn          : in  std_logic;
    mclkOut        : out std_logic;                -- MCLK (master clock): runs the converter chips' internal circuitry.
    sclkOut        : out std_logic;                -- SCLK (bit clock): one data bit moves across the wire per SCLK period.
    lrckOut        : out std_logic;                -- LRCK (word select): low while the left channel's sample is sent, high while the right channel's is sent.
    frameStrobeOut : out std_logic;
    sclkFallEnOut  : out std_logic;
    sclkRiseEnOut  : out std_logic;
    bitIdxOut      : out unsigned(4 downto 0)
  );
end entity audio_timebase;

architecture audio_timebase of audio_timebase is

  constant PHASE_WIDTH : positive := 11;
  constant MCLK_BIT    : natural  := 2;                 -- 16 clkIn cycles = 1 MCLK period
  constant SCLK_BIT    : natural  := 4;                 -- 32 clkIn cycles = 1 SCLK period
  constant LRCK_BIT    : natural  := PHASE_WIDTH - 1;

  signal phaseR       : unsigned(PHASE_WIDTH - 1 downto 0);
  signal frameStrobeR : std_logic;
  signal sclkFallEnR  : std_logic;
  signal sclkRiseEnR  : std_logic;

begin

  assert 2 ** PHASE_WIDTH = FRAME_CYCLES
    report "audio_timebase: phase counter length does not match FRAME_CYCLES"
    severity failure;

  -- EXPLAINED(human) c05
  --
  --  timebaseProc uses a counter register phaseR and counter variable nextPhaseVar
  --  mclkOut, sclkOut, lrckOut are high when the relevant bit at *_BIT in phaseR is high
  --    this generates three different clocks based on the one input clock, that are controlled via constants
  --  sclkFallEnOut, sclkRiseEnOut track the rising and falling edge of sclk
  --    this is the i2s bit enables
  --  bitIdxOut is = LRCK_BIT - 1 (9) downto SCLK_BIT + 1 (5) in phaseR
  --    bitIdxOut is a 5 bit vector that tells the i2s receiver and transmitter how which data bit is crossing the wire. it increments once per SCLK period
  --  frameStrobeOut goes high when nextPhaseVar overflows
  --
  timebaseProc : process (clkIn)
    variable nextPhaseVar : unsigned(PHASE_WIDTH - 1 downto 0);
  begin
    if rising_edge(clkIn) then
      if rstIn = '1' then
        phaseR       <= (others => '1');
        frameStrobeR <= '0';
        sclkFallEnR  <= '0';
        sclkRiseEnR  <= '0';
      else
        nextPhaseVar := phaseR + 1;
        phaseR       <= nextPhaseVar;
        frameStrobeR <= '1' when nextPhaseVar = 0 else '0';
        sclkFallEnR  <= '1' when nextPhaseVar(SCLK_BIT downto 0) = 0 else '0';
        sclkRiseEnR  <= '1' when nextPhaseVar(SCLK_BIT downto 0) = 2 ** SCLK_BIT else '0';
      end if;
    end if;
  end process timebaseProc;

  mclkOut        <= phaseR(MCLK_BIT);
  sclkOut        <= phaseR(SCLK_BIT);
  lrckOut        <= phaseR(LRCK_BIT);
  frameStrobeOut <= frameStrobeR;
  sclkFallEnOut  <= sclkFallEnR;
  sclkRiseEnOut  <= sclkRiseEnR;
  bitIdxOut      <= phaseR(LRCK_BIT - 1 downto SCLK_BIT + 1);

end architecture audio_timebase;
