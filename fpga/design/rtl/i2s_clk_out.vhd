-- EXPLAINED(human) c49
-- i2s_clk_out takes the mclkIn sclkIn and lrckIn generated in audio_timebase and preps them to be sent via xilinx ODDR to the pmod i2s peripheral
library ieee;
use ieee.std_logic_1164.all;

library unisim;
use unisim.vcomponents.all;

entity i2s_clk_out is
  port (
    clkIn   : in  std_logic;
    mclkIn  : in  std_logic;
    sclkIn  : in  std_logic;
    lrckIn  : in  std_logic;
    mclkOut : out std_logic;
    sclkOut : out std_logic;
    lrckOut : out std_logic
  );
end entity i2s_clk_out;

architecture i2s_clk_out of i2s_clk_out is

  constant MCLK_IDX : natural := 0;
  constant SCLK_IDX : natural := 1;
  constant LRCK_IDX : natural := 2;

  signal coreClks : std_logic_vector(LRCK_IDX downto MCLK_IDX);
  signal pinClks  : std_logic_vector(LRCK_IDX downto MCLK_IDX);

begin

  coreClks(MCLK_IDX) <= mclkIn;
  coreClks(SCLK_IDX) <= sclkIn;
  coreClks(LRCK_IDX) <= lrckIn;

  outputGen : for i in coreClks'range generate

    -- EXPLAINED(human) c50
    -- one ODDR instance is generated per clock that needs to be sent to the pmod i2s peripheral
    -- an ODDR (output double data rate) is used here synchronize all three coreClks to the system clock
    outputReg : ODDR
      generic map (
        DDR_CLK_EDGE => "SAME_EDGE"
      )
      port map (
        Q  => pinClks(i),
        C  => clkIn,
        CE => '1',
        D1 => coreClks(i),
        D2 => coreClks(i),
        R  => '0',
        S  => '0'
      );

  end generate outputGen;

  mclkOut <= pinClks(MCLK_IDX);
  sclkOut <= pinClks(SCLK_IDX);
  lrckOut <= pinClks(LRCK_IDX);

end architecture i2s_clk_out;
