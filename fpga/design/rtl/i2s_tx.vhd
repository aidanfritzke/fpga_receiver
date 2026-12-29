-- EXPLAINED(human) c22
-- i2s_tx.vhd is an i2s standard transmit core
-- a 32 bit audio sample is taken on sAxisTdataIn, transformed into 24 bit dac sample, stored in left or right channel, then in a shift reg, and then sent out serially to dac on sdataOut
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

  -- EXPLAINED(human) c23
  -- bufferProc transformers the audio sample from 32 bit audio to 24 bit dac sample using roundShift -> left or right channel depending on sAxisTlastIn
  -- it also tracks that if samples from both channels have been received, overflow goes high if after roundShift on the input data (roundedVar) is larger than CONV_WIDTH
  -- once both left and right channels are populated with the 24 bit dac sample, a flag (fullR) goes high that one frame is ready to be loaded into the shift register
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

  -- EXPLAINED(human) c24
  -- shiftProc stores both channels samples in a shift reg, which is then sent to the dac serially
  -- the shift reg is needed because DELAY_BIT and PAD_BITS are added to both the left and right channel samples so the dac can process the frame correctly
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
