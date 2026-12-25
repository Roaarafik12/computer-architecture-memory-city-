-- Memory City package: op codes, block states, the array types used by the
-- city, and the component declaration of the cache unit.
library ieee;
use ieee.std_logic_1164.all;

package memory_city_pkg is

  -- op codes
  constant OP_NOP   : std_logic_vector(2 downto 0) := "000";
  constant OP_ALLOC : std_logic_vector(2 downto 0) := "001";
  constant OP_FREE  : std_logic_vector(2 downto 0) := "010";
  constant OP_WRITE : std_logic_vector(2 downto 0) := "011";
  constant OP_READ  : std_logic_vector(2 downto 0) := "100";
  constant OP_LEAK  : std_logic_vector(2 downto 0) := "101";
  constant OP_OVER  : std_logic_vector(2 downto 0) := "110";
  constant OP_MISS  : std_logic_vector(2 downto 0) := "111";

  -- block states
  constant S_FREE    : std_logic_vector(1 downto 0) := "00";
  constant S_USED    : std_logic_vector(1 downto 0) := "01";
  constant S_LEAK    : std_logic_vector(1 downto 0) := "10";
  constant S_CORRUPT : std_logic_vector(1 downto 0) := "11";

  -- the city
  type st_arr is array (0 to 31) of std_logic_vector(1 downto 0);
  type val_arr is array (0 to 31) of std_logic_vector(6 downto 0);
  type own_arr is array (0 to 31) of std_logic_vector(2 downto 0);
  type ord_arr is array (0 to 31) of std_logic_vector(4 downto 0);
  type cache_arr is array (0 to 3) of std_logic_vector(5 downto 0);

  component cache_unit is
    port (
      clk           : in  std_logic;
      rst           : in  std_logic;
      do_access     : in  std_logic; -- one access to blk
      do_thrash     : in  std_logic; -- six accesses, block 0 / 4
      blk           : in  std_logic_vector(4 downto 0);
      hit           : out std_logic; -- result of do_access
      thrash_misses : out std_logic_vector(2 downto 0); -- misses inside do_thrash
      hits_out      : out std_logic_vector(7 downto 0);
      misses_out    : out std_logic_vector(7 downto 0);
      cache_flat    : out std_logic_vector(23 downto 0)
    );
  end component;

end memory_city_pkg;
