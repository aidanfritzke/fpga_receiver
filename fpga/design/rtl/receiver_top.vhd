-- EXPLAINED(human) c56
-- milestone 2:
-- receiver_top ties together clk_gen receiver_core and i2s_clk_out to complete the loopback functionality: passthrough audio through pmod i2s peripheral and basys3 board
-- line level audio samples are played through the pmod line-in, adc turns into digital used in fpga, that digital sample is sent through receiver_core and back out to the dac on the pmod for line-out to listen to
library ieee;
use ieee.std_logic_1164.all;

entity receiver_top is
  port (
    clkIn       : in  std_logic;
    dacMclkOut  : out std_logic;
    dacLrckOut  : out std_logic;
    dacSclkOut  : out std_logic;
    dacSdataOut : out std_logic;
    adcMclkOut  : out std_logic;
    adcLrckOut  : out std_logic;
    adcSclkOut  : out std_logic;
    adcSdataIn  : in  std_logic
  );
end entity receiver_top;

architecture receiver_top of receiver_top is

  component clk_gen is
    port (
      clkIn  : in  std_logic;
      clkOut : out std_logic;
      rstOut : out std_logic
    );
  end component clk_gen;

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

  component i2s_clk_out is
    port (
      clkIn   : in  std_logic;
      mclkIn  : in  std_logic;
      sclkIn  : in  std_logic;
      lrckIn  : in  std_logic;
      mclkOut : out std_logic;
      sclkOut : out std_logic;
      lrckOut : out std_logic
    );
  end component i2s_clk_out;

  signal clkSys : std_logic;
  signal rst    : std_logic;
  signal mclk   : std_logic;
  signal sclk   : std_logic;
  signal lrck   : std_logic;

begin

  -- EXPLAINED(human) c57
  -- clk_gen is used to generate the desired system clock based on the board clock, as well as the reset
  clkGen : clk_gen
    port map (
      clkIn  => clkIn,
      clkOut => clkSys,
      rstOut => rst
    );

  -- EXPLAINED(human) c58
  -- receiver core provides the basic loopback functionality by tying together i2s_rx -> i2s_tx
  core : receiver_core
    port map (
      clkIn         => clkSys,
      rstIn         => rst,
      mclkOut       => mclk,
      sclkOut       => sclk,
      lrckOut       => lrck,
      adcSdataIn    => adcSdataIn,
      dacSdataOut   => dacSdataOut,
      rxOverrunOut  => open,
      txUnderrunOut => open,
      overflowOut   => open
    );

  -- EXPLAINED(human) c59
  -- i2s_clk_out synchronizer mclkOut sclkOut lrckOut to system clock and sends to the pmod i2s peripheral dac
  dacClkOut : i2s_clk_out
    port map (
      clkIn   => clkSys,
      mclkIn  => mclk,
      sclkIn  => sclk,
      lrckIn  => lrck,
      mclkOut => dacMclkOut,
      sclkOut => dacSclkOut,
      lrckOut => dacLrckOut
    );

  -- EXPLAINED(human) c60
  -- i2s_clk_out synchronizer mclkOut sclkOut lrckOut to system clock and sends to the pmod i2s peripheral adc
  adcClkOut : i2s_clk_out
    port map (
      clkIn   => clkSys,
      mclkIn  => mclk,
      sclkIn  => sclk,
      lrckIn  => lrck,
      mclkOut => adcMclkOut,
      sclkOut => adcSclkOut,
      lrckOut => adcLrckOut
    );

end architecture receiver_top;
