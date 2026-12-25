-- FPGA top for Memory City.
-- The city entity also carries the flattened "whole city" buses that the
-- testbench writes to sim_log.txt. Those are about 440 extra output pins, which
-- no Spartan-6 package has, so they are left open here: the synthesiser trims
-- them and the chip only sees the real pins.
library ieee;
use ieee.std_logic_1164.all;
use work.memory_city_pkg.all;

entity memory_city_fpga is
  port (
    clk        : in  std_logic;
    rst        : in  std_logic;
    op         : in  std_logic_vector(2 downto 0);
    blk        : in  std_logic_vector(4 downto 0);
    din        : in  std_logic_vector(6 downto 0);
    hits       : out std_logic_vector(7 downto 0);
    misses     : out std_logic_vector(7 downto 0);
    last_hit   : out std_logic;
    status     : out std_logic_vector(3 downto 0);
    info1      : out std_logic_vector(5 downto 0);
    info2      : out std_logic_vector(5 downto 0);
    dout       : out std_logic_vector(6 downto 0);
    dout_valid : out std_logic
  );
end memory_city_fpga;

architecture rtl of memory_city_fpga is
begin

  city : entity work.memory_city
    port map (
      clk => clk,
      rst => rst,
      op => op,
      blk => blk,
      din => din,
      hits => hits,
      misses => misses,
      last_hit => last_hit,
      status => status,
      info1 => info1,
      info2 => info2,
      dout => dout,
      dout_valid => dout_valid,
      state_flat => open,
      value_flat => open,
      hasv_flat => open,
      owner_flat => open,
      cache_flat => open
    );

end rtl;
