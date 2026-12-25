-- Memory City: 32-block memory + 4-slot direct-mapped cache.
-- Top level: the city itself, plus the cache unit it instantiates.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.memory_city_pkg.all;

entity memory_city is
  port (
    clk         : in  std_logic;
    rst         : in  std_logic; -- Reset button
    op          : in  std_logic_vector(2 downto 0); -- which button
    blk         : in  std_logic_vector(4 downto 0); -- block number 0..31
    din         : in  std_logic_vector(6 downto 0); -- value to write 0..99
    hits        : out std_logic_vector(7 downto 0);
    misses      : out std_logic_vector(7 downto 0);
    last_hit    : out std_logic;
    status      : out std_logic_vector(3 downto 0);
    info1       : out std_logic_vector(5 downto 0);
    info2       : out std_logic_vector(5 downto 0);
    dout        : out std_logic_vector(6 downto 0);
    dout_valid  : out std_logic;
    state_flat  : out std_logic_vector(63 downto 0);
    value_flat  : out std_logic_vector(223 downto 0);
    hasv_flat   : out std_logic_vector(31 downto 0);
    owner_flat  : out std_logic_vector(95 downto 0);
    cache_flat  : out std_logic_vector(23 downto 0)
  );
end memory_city;

architecture rtl of memory_city is

  -- the city
  signal st : st_arr;
  signal val : val_arr;
  signal own : own_arr;
  signal hasv : std_logic_vector(31 downto 0);
  signal ord : ord_arr;
  signal ord_n : unsigned(5 downto 0);
  signal next_owner : unsigned(2 downto 0);

  -- results
  signal lasthit_r : std_logic;
  signal status_r : std_logic_vector(3 downto 0);
  signal info1_r : std_logic_vector(5 downto 0);
  signal info2_r : std_logic_vector(5 downto 0);
  signal dout_r : std_logic_vector(6 downto 0) := (others => '0');
  signal dvalid_r : std_logic;

  -- combinational helpers
  signal free_idx : integer range -1 to 31;
  signal ord_state : st_arr;
  signal pop_idx : integer range -1 to 31;
  signal over_idx : integer range -1 to 31;
  signal b_int : integer range 0 to 31;

  -- cache unit wiring
  signal do_access : std_logic;
  signal do_thrash : std_logic;
  signal hit : std_logic;
  signal thrash_misses : std_logic_vector(2 downto 0);
  signal hits_c : std_logic_vector(7 downto 0);
  signal misses_c : std_logic_vector(7 downto 0);

begin

  b_int <= to_integer(unsigned(blk));

  -- a WRITE or READ of a used block touches the cache once
  do_access <= '1' when (op = OP_WRITE or op = OP_READ) and st(b_int) = S_USED else '0';
  -- the thrashing button walks block 0 and block 4 six times
  do_thrash <= '1' when op = OP_MISS else '0';

  cache : entity work.cache_unit
    port map (
      clk => clk,
      rst => rst,
      do_access => do_access,
      do_thrash => do_thrash,
      blk => blk,
      hit => hit,
      thrash_misses => thrash_misses,
      hits_out => hits_c,
      misses_out => misses_c,
      cache_flat => cache_flat
    );

  -- first FREE block, lowest index first
  process (st)
    variable f : integer range -1 to 31;
  begin
    f := -1;
    for k in 31 downto 0 loop
      if st(k) = S_FREE then
        f := k;
      end if;
    end loop;
    free_idx <= f;
  end process;

  -- look up the state of every block that sits in the allocation stack
  process (st, ord)
  begin
    for k in 0 to 31 loop
      ord_state(k) <= st(to_integer(unsigned(ord(k))));
    end loop;
  end process;

  -- FREE target: the newest stack entry that is still USED
  process (ord_n, ord_state)
    variable t : integer range -1 to 31;
  begin
    t := -1;
    for k in 0 to 31 loop
      if to_unsigned(k, 6) < ord_n and ord_state(k) = S_USED then
        t := k;
      end if;
    end loop;
    pop_idx <= t;
  end process;

  -- OVER target: the newest stack entry that is still USED as well
  process (ord_n, ord_state)
    variable t : integer range -1 to 31;
  begin
    t := -1;
    for k in 31 downto 0 loop
      if t = -1 and to_unsigned(k, 6) < ord_n and ord_state(k) = S_USED then
        t := k;
      end if;
    end loop;
    over_idx <= t;
  end process;

  -- one operation per clock
  process (clk)
    variable b : integer range 0 to 31;
    variable f : integer range -1 to 31;
    variable tgt : integer range -1 to 31;
    variable victim : integer range -1 to 31;
    variable nb : integer range -1 to 32;
    variable cnt : integer range 0 to 3;
    variable lh : std_logic;
  begin
    if rising_edge(clk) then

      status_r <= "0000";
      info1_r <= "000000";
      info2_r <= "000000";
      dvalid_r <= '0';
      lh := lasthit_r;

      if rst = '1' then
        for k in 0 to 31 loop
          st(k) <= S_FREE;
          val(k) <= (others => '0');
          own(k) <= (others => '0');
          ord(k) <= (others => '0');
        end loop;
        hasv <= (others => '0');
        ord_n <= (others => '0');
        next_owner <= (others => '0');
        lasthit_r <= '0';
        status_r <= "1110"; -- City reset

      else
        b := to_integer(unsigned(blk));

        case op is

          when OP_ALLOC =>
            f := free_idx;
            if f = -1 then
              status_r <= "0010"; -- out of memory
            else
              st(f) <= S_USED;
              own(f) <= std_logic_vector(next_owner);
              hasv(f) <= '0';
              ord(to_integer(ord_n)) <= std_logic_vector(to_unsigned(f, 5));
              ord_n <= ord_n + 1;
              if next_owner = 5 then
                next_owner <= (others => '0');
              else
                next_owner <= next_owner + 1;
              end if;
              status_r <= "0001"; -- allocated
              info1_r <= std_logic_vector(to_unsigned(f, 6));
            end if;

          when OP_FREE =>
            tgt := -1;
            if pop_idx /= -1 then
              tgt := to_integer(unsigned(ord(pop_idx)));
              ord_n <= to_unsigned(pop_idx, 6);
            else
              ord_n <= (others => '0');
            end if;
            if tgt = -1 then
              status_r <= "0100"; -- nothing to free
            else
              st(tgt) <= S_FREE;
              hasv(tgt) <= '0';
              status_r <= "0011"; -- freed
              info1_r <= std_logic_vector(to_unsigned(tgt, 6));
            end if;

          when OP_WRITE =>
            if st(b) = S_USED then
              val(b) <= din;
              hasv(b) <= '1';
              lh := hit;
              status_r <= "0101"; -- wrote
              info1_r <= std_logic_vector(to_unsigned(b, 6));
              dout_r <= din;
              dvalid_r <= '1';
            else
              status_r <= "0110"; -- no house there
              info1_r <= std_logic_vector(to_unsigned(b, 6));
            end if;

          when OP_READ =>
            if st(b) = S_USED then
              lh := hit;
              info1_r <= std_logic_vector(to_unsigned(b, 6));
              if hasv(b) = '1' then
                dout_r <= val(b);
                dvalid_r <= '1';
              end if;
              if hit = '1' then
                status_r <= "0111"; -- read hit
              else
                status_r <= "1000"; -- read miss
              end if;
            else
              status_r <= "0110";
              info1_r <= std_logic_vector(to_unsigned(b, 6));
            end if;

          when OP_LEAK =>
            cnt := 0;
            for k in 0 to 31 loop
              if st(k) = S_FREE and cnt < 3 then
                st(k) <= S_LEAK;
                cnt := cnt + 1;
              end if;
            end loop;
            if cnt = 0 then
              status_r <= "1010"; -- no free space to leak
            else
              status_r <= "1001"; -- memory leak
              info1_r <= std_logic_vector(to_unsigned(cnt, 6));
            end if;

          when OP_OVER =>
            if over_idx = -1 then
              status_r <= "1011"; -- allocate first
            else
              victim := to_integer(unsigned(ord(over_idx)));
              nb := victim + 1;
              if nb >= 32 then
                nb := victim - 1;
              end if;
              st(nb) <= S_CORRUPT;
              status_r <= "1100"; -- buffer overflow
              info1_r <= std_logic_vector(to_unsigned(victim, 6));
              info2_r <= std_logic_vector(to_unsigned(nb, 6));
            end if;

          when OP_MISS =>
            lh := '0'; -- the six accesses always end on a miss
            status_r <= "1101"; -- thrashing
            info1_r <= "000" & thrash_misses;

          when others =>
            null;
        end case;

        lasthit_r <= lh;
      end if;
    end if;
  end process;

  -- results out
  hits <= hits_c;
  misses <= misses_c;
  last_hit <= lasthit_r;
  status <= status_r;
  info1 <= info1_r;
  info2 <= info2_r;
  dout <= dout_r;
  dout_valid <= dvalid_r;

  -- whole city, flattened
  flat : for k in 0 to 31 generate
    state_flat(2*k+1 downto 2*k) <= st(k);
    value_flat(7*k+6 downto 7*k) <= val(k);
    owner_flat(3*k+2 downto 3*k) <= own(k);
    hasv_flat(k) <= hasv(k);
  end generate;

end rtl;
