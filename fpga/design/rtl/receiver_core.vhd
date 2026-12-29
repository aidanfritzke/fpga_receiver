-- EXPLAINED(human) c34
-- receiver_core.vhd (milestone 2)stiches together the i2s_rx and i2s_tx blocks for audio passthrough
-- sample path: adcSdataIn -> sdataIn -> rxAxisTdata -> sAxisTdataIn -> sdataOut-> dacSdataOut
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.receiver_pkg.all;

entity receiver_core is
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
end entity receiver_core;

architecture receiver_core of receiver_core is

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

  signal lrck         : std_logic;
  signal frameStrobe  : std_logic;
  signal sclkFallEn   : std_logic;
  signal sclkRiseEn   : std_logic;
  signal bitIdx       : unsigned(4 downto 0);
  signal rxAxisTdata  : std_logic_vector(AUDIO_WIDTH - 1 downto 0);
  signal rxAxisTvalid : std_logic;
  signal rxAxisTlast  : std_logic;
  signal rxAxisTready : std_logic;

begin

  -- EXPLAINED(human) c35
  -- audio_timebase is needed becuase it sends sclk to the pmod i2s peripheral adc and dac
  -- i2s_rx and i2s_tx need signals from audio_timebase to function
  timebase : audio_timebase
    port map (
      clkIn          => clkIn,
      rstIn          => rstIn,
      mclkOut        => mclkOut,
      sclkOut        => sclkOut,
      lrckOut        => lrck,
      frameStrobeOut => frameStrobe,
      sclkFallEnOut  => sclkFallEn,
      sclkRiseEnOut  => sclkRiseEn,
      bitIdxOut      => bitIdx
    );

  -- EXPLAINED(human) c36
  -- i2s_rx accepts samples from the adc on the pmod i2s peripheral and sends them to i2s_tx
  rx : i2s_rx
    port map (
      clkIn          => clkIn,
      rstIn          => rstIn,
      lrckIn         => lrck,
      sclkRiseEnIn   => sclkRiseEn,
      bitIdxIn       => bitIdx,
      sdataIn        => adcSdataIn,
      mAxisTdataOut  => rxAxisTdata,
      mAxisTvalidOut => rxAxisTvalid,
      mAxisTlastOut  => rxAxisTlast,
      mAxisTreadyIn  => rxAxisTready,
      overrunOut     => rxOverrunOut
    );

  -- EXPLAINED(human) c37
  -- i2s_tx accepts samples from i2s_rx and sends them to the dac on the pmod i2s peripheral
  tx : i2s_tx
    port map (
      clkIn          => clkIn,
      rstIn          => rstIn,
      frameStrobeIn  => frameStrobe,
      sclkFallEnIn   => sclkFallEn,
      sAxisTdataIn   => rxAxisTdata,
      sAxisTvalidIn  => rxAxisTvalid,
      sAxisTlastIn   => rxAxisTlast,
      sAxisTreadyOut => rxAxisTready,
      sdataOut       => dacSdataOut,
      underrunOut    => txUnderrunOut,
      overflowOut    => overflowOut
    );

  lrckOut <= lrck;

end architecture receiver_core;
