-- 4-slot direct-mapped cache: slot = block mod 4.
-- An entry is "000000" when empty, otherwise '1' & block number.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.memory_city_pkg.all;

entity cache_unit is
  port (
    clk           : in  std_logic;
    rst           : in  std_logic;
    do_access     : in  std_logic;
    do_thrash     : in  std_logic;
    blk           : in  std_logic_vector(4 downto 0);
    hit           : out std_logic;
    thrash_misses : out std_logic_vector(2 downto 0);
    hits_out      : out std_logic_vector(7 downto 0);
    misses_out    : out std_logic_vector(7 downto 0);
    cache_flat    : out std_logic_vector(23 downto 0)
  );
end cache_unit;

architecture rtl of cache_unit is
  signal cache : cache_arr;
  signal hits_r, misses_r : unsigned(7 downto 0);
  signal slot0 : std_logic_vector(5 downto 0);
begin

  slot0 <= cache(0);

  -- what a single access would do, right now
  hit <= '1' when cache(to_integer(unsigned(blk(1 downto 0)))) = ('1' & blk) else '0';

  -- block 0 and block 4 share slot 0, so six alternating accesses end the same way:
  -- one hit only if slot 0 already holds block 0, then five misses
  thrash_misses <= "101" when slot0 = "100000" else "110";

  process (clk)
    variable slot : integer range 0 to 3;
    variable nh, nm : unsigned(7 downto 0);
    variable c0 : std_logic_vector(5 downto 0);
    variable tv : std_logic_vector(5 downto 0);
  begin
    if rising_edge(clk) then
      nh := hits_r;
      nm := misses_r;
      if rst = '1' then
        for k in 0 to 3 loop
          cache(k) <= (others => '0');
        end loop;
        nh := (others => '0');
        nm := (others => '0');
      elsif do_thrash = '1' then
        c0 := cache(0);
        for i in 0 to 5 loop
          if (i mod 2) = 0 then
            tv := '1' & "00000";
          else
            tv := '1' & "00100";
          end if;
          if c0 = tv then
            nh := nh + 1;
          else
            nm := nm + 1;
            c0 := tv;
          end if;
        end loop;
        cache(0) <= c0;
      elsif do_access = '1' then
        slot := to_integer(unsigned(blk(1 downto 0)));
        if cache(slot) = ('1' & blk) then
          nh := nh + 1;
        else
          nm := nm + 1;
          cache(slot) <= '1' & blk;
        end if;
      end if;
      hits_r <= nh;
      misses_r <= nm;
    end if;
  end process;

  hits_out <= std_logic_vector(hits_r);
  misses_out <= std_logic_vector(misses_r);

  flatc : for k in 0 to 3 generate
    cache_flat(6*k+5 downto 6*k) <= cache(k);
  end generate;

end rtl;
