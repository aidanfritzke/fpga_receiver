-- EXPLAINED(human) c11
-- i2s_rx.vhd is an i2s standard receive core
-- a 24 bit adc sample is received serially on sdataIn, stored in a shift register, then in either the left or right channel, then is converted to 32 bit audio sample to be sent to next step of dsp
-- INPUTS:
-- clk, rst from a clk_gen.vhd
-- lrckIn, sclkRiseEnIn, bitIdxIn from audio_timebase.vhd
-- sdataIn from the ADC
-- mAxisTreadyIn from the next step in the dsp chain, input_select.vhd
-- OUTPUTS:
-- mAxisTdataOut, mAxisTvalidOut, mAxisTlastOut to the next step in the dsp chain, input_select.vhd
-- overrunOut to system_regs.vhd
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.receiver_pkg.all;

entity i2s_rx is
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
end entity i2s_rx;

architecture i2s_rx of i2s_rx is

  constant LSB_IDX : natural := CONV_WIDTH;

  signal shiftR    : convSample;
  signal leftR     : convSample;
  signal rightR    : convSample;
  signal slotDoneR : std_logic;
  signal frameDone : std_logic;
  signal tdataR    : audioWord;
  signal tvalidR   : std_logic;
  signal tlastR    : std_logic;
  signal overrunR  : std_logic;

begin

  -- EXPLAINED(human) c12
  -- captureProc stores serial data input (sDataIn) on every rising edge of the bit clock (sclkRiseEnIn) in shift register (shiftR)
  -- it works in tandem with streamProc to store shiftR in either leftR or rightR (which channel the sample comes from) based on lrckIn, here is the control for leftR
  -- a done flag (slotDoneR) is set to sclkRiseEnIn when bitIdxIn = 24, with a reset
  -- frameDone is high when slotDoneR and lrckIn are 1 (lrck = 1 also means store sample in rightR)
  captureProc : process (clkIn)
  begin
    if rising_edge(clkIn) then
      if sclkRiseEnIn = '1' then
        shiftR <= shiftR(CONV_WIDTH - 2 downto 0) & sdataIn;
      end if;
      if slotDoneR = '1' and lrckIn = '0' then
        leftR <= shiftR;
      end if;
      slotDoneR <= sclkRiseEnIn when bitIdxIn = LSB_IDX else '0';
      if rstIn = '1' then
        slotDoneR <= '0';
      end if;
    end if;
  end process captureProc;

  frameDone <= slotDoneR and lrckIn;

  -- EXPLAINED(human) c13
  -- streamProc controls when to store shiftR in rightR, converting leftR and rightR from 24 bit adc samples to 32 bit audio samples with convToAudio
  -- it also controls the backpressure overrunR flag, as well as master data, valid, and out signals
  -- the module needs this process between the captured samples and the next block because it needs to be able to ensure: 
  -- A frame is accepted into the next step of the dsp before a new frame arrives. If the new frame arrives to early or the processing is not fast enough, the new frame is dropped.
  -- The frame is dropped so that left and right channel samples are never swapped
  streamProc : process (clkIn)
    variable bufferFreeVar : boolean;
  begin
    if rising_edge(clkIn) then
      bufferFreeVar := tvalidR = '0';
      overrunR      <= '0';
      if tvalidR = '1' and mAxisTreadyIn = '1' then
        bufferFreeVar := tlastR = '1';
        tdataR        <= convToAudio(rightR);
        tvalidR       <= not tlastR;
        tlastR        <= '1';
      end if;
      if frameDone = '1' then
        if bufferFreeVar then
          tdataR  <= convToAudio(leftR);
          rightR  <= shiftR;
          tvalidR <= '1';
          tlastR  <= '0';
        else
          overrunR <= '1';
        end if;
      end if;
      if rstIn = '1' then
        tvalidR  <= '0';
        tlastR   <= '0';
        overrunR <= '0';
      end if;
    end if;
  end process streamProc;

  mAxisTdataOut  <= std_logic_vector(tdataR);
  mAxisTvalidOut <= tvalidR;
  mAxisTlastOut  <= tlastR;
  overrunOut     <= overrunR;

end architecture i2s_rx;
