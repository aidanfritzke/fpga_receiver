-- EXPLAIN(human) c22
--
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.receiver_pkg.all;

entity i2s_tx is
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
end entity i2s_tx;

architecture i2s_tx of i2s_tx is

  constant SLOT_WIDTH : positive := 32;
  constant DELAY_BIT  : signed(0 downto 0) := (others => '0');
  constant PAD_BITS   : signed(SLOT_WIDTH - CONV_WIDTH - 2 downto 0) := (others => '0');

  signal leftR     : convSample;
  signal rightR    : convSample;
  signal fullR     : std_logic;
  signal underrunR : std_logic;
  signal overflowR : std_logic;
  signal shiftR    : signed(2 * SLOT_WIDTH - 1 downto 0);

begin

  -- EXPLAIN(human) c23
  --
  bufferProc : process (clkIn)
    variable roundedVar : audioWord;
  begin
    if rising_edge(clkIn) then
      underrunR <= frameStrobeIn and not fullR;
      overflowR <= '0';
      if frameStrobeIn = '1' then
        fullR <= '0';
      end if;
      if sAxisTvalidIn = '1' and fullR = '0' then
        roundedVar := roundShift(signed(sAxisTdataIn), AUDIO_FRAC - CONV_FRAC, AUDIO_WIDTH);
        if sAxisTlastIn = '0' then
          leftR <= satResize(roundedVar, CONV_WIDTH);
        else
          rightR <= satResize(roundedVar, CONV_WIDTH);
          fullR  <= '1';
        end if;
        overflowR <= '0' when fitsIn(roundedVar, CONV_WIDTH) else '1';
      end if;
      if rstIn = '1' then
        fullR     <= '0';
        underrunR <= '0';
        overflowR <= '0';
      end if;
    end if;
  end process bufferProc;

  -- EXPLAIN(human) c24
  --
  shiftProc : process (clkIn)
  begin
    if rising_edge(clkIn) then
      if frameStrobeIn = '1' then
        if fullR = '1' then
          shiftR <= DELAY_BIT & leftR & PAD_BITS & DELAY_BIT & rightR & PAD_BITS;
        else
          shiftR <= (others => '0');
        end if;
      elsif sclkFallEnIn = '1' then
        shiftR <= shift_left(shiftR, 1);
      end if;
    end if;
  end process shiftProc;

  sAxisTreadyOut <= not fullR;
  sdataOut       <= shiftR(shiftR'left);
  underrunOut    <= underrunR;
  overflowOut    <= overflowR;

end architecture i2s_tx;
