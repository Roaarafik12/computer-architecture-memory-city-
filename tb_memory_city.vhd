-- Testbench for memory_city: runs the buttons in order and writes sim_log.txt
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_memory_city is
end tb_memory_city;

architecture sim of tb_memory_city is
  signal clk : std_logic := '0';
  signal done : boolean := false;
  signal rst : std_logic := '0';
  signal op : std_logic_vector(2 downto 0) := "000";
  signal blk : std_logic_vector(4 downto 0) := (others => '0');
  signal din : std_logic_vector(6 downto 0) := (others => '0');
  signal hits, misses : std_logic_vector(7 downto 0);
  signal last_hit, dout_valid : std_logic;
  signal status : std_logic_vector(3 downto 0);
  signal info1, info2 : std_logic_vector(5 downto 0);
  signal dout : std_logic_vector(6 downto 0);
  signal state_flat : std_logic_vector(63 downto 0);
  signal value_flat : std_logic_vector(223 downto 0);
  signal hasv_flat : std_logic_vector(31 downto 0);
  signal owner_flat : std_logic_vector(95 downto 0);
  signal cache_flat : std_logic_vector(23 downto 0);

  constant OP_NOP   : std_logic_vector(2 downto 0) := "000";
  constant OP_ALLOC : std_logic_vector(2 downto 0) := "001";
  constant OP_FREE  : std_logic_vector(2 downto 0) := "010";
  constant OP_WRITE : std_logic_vector(2 downto 0) := "011";
  constant OP_READ  : std_logic_vector(2 downto 0) := "100";
  constant OP_LEAK  : std_logic_vector(2 downto 0) := "101";
  constant OP_OVER  : std_logic_vector(2 downto 0) := "110";
  constant OP_MISS  : std_logic_vector(2 downto 0) := "111";

  file logf : text open write_mode is "sim_log.txt";
begin

  uut : entity work.memory_city
    port map (clk => clk, rst => rst, op => op, blk => blk, din => din,
              hits => hits, misses => misses, last_hit => last_hit,
              status => status, info1 => info1, info2 => info2,
              dout => dout, dout_valid => dout_valid,
              state_flat => state_flat, value_flat => value_flat,
              hasv_flat => hasv_flat, owner_flat => owner_flat,
              cache_flat => cache_flat);

  -- 10 ns clock, stops when the stimulus is finished
  clk_gen : process
  begin
    while not done loop
      clk <= '0'; wait for 5 ns;
      clk <= '1'; wait for 5 ns;
    end loop;
    wait;
  end process;

  stim : process
    variable l : line;
    variable step : integer := 0;

    procedure wint (x : in integer) is
    begin
      write(l, x);
      write(l, ' ');
    end procedure;

    -- one button press = one clock edge, then one line in the log
    procedure press (o : in std_logic_vector(2 downto 0);
                     b : in integer; d : in integer; r : in std_logic) is
      variable t : integer;
    begin
      op <= o;
      blk <= std_logic_vector(to_unsigned(b, 5));
      din <= std_logic_vector(to_unsigned(d, 7));
      rst <= r;
      wait until rising_edge(clk);
      wait for 1 ns; -- let the outputs settle
      op <= OP_NOP; rst <= '0';
      -- one line: step op status info1 info2 lasthit hits misses dout doutvalid
      wint(step);
      wint(to_integer(unsigned(o)));
      wint(to_integer(unsigned(status)));
      wint(to_integer(unsigned(info1)));
      wint(to_integer(unsigned(info2)));
      if last_hit = '1' then wint(1); else wint(0); end if;
      wint(to_integer(unsigned(hits)));
      wint(to_integer(unsigned(misses)));
      wint(to_integer(unsigned(dout)));
      if dout_valid = '1' then wint(1); else wint(0); end if;
      -- 32 states
      for k in 0 to 31 loop
        wint(to_integer(unsigned(state_flat(2*k+1 downto 2*k))));
      end loop;
      -- 32 values (-1 = no value)
      for k in 0 to 31 loop
        if hasv_flat(k) = '1' then
          wint(to_integer(unsigned(value_flat(7*k+6 downto 7*k))));
        else
          wint(-1);
        end if;
      end loop;
      -- 32 owners
      for k in 0 to 31 loop
        wint(to_integer(unsigned(owner_flat(3*k+2 downto 3*k))));
      end loop;
      -- 4 cache slots (-1 = empty)
      for k in 0 to 3 loop
        if cache_flat(6*k+5) = '1' then
          wint(to_integer(unsigned(cache_flat(6*k+4 downto 6*k))));
        else
          wint(-1);
        end if;
      end loop;
      writeline(logf, l);
      step := step + 1;
    end procedure;
  begin
    -- 1) reset, then the Cache Miss button: 0,4,0,4,0,4 -> 6 misses
    press(OP_NOP, 0, 0, '1');
    press(OP_MISS, 0, 0, '0');
    assert hits = "00000000" report "FAIL: hits should be 0" severity error;
    assert misses = "00000110" report "FAIL: misses should be 6" severity error;

    -- 2) reset again, then a normal story
    press(OP_NOP, 0, 0, '1');
    press(OP_ALLOC, 0, 0, '0');
    press(OP_ALLOC, 0, 0, '0');
    press(OP_ALLOC, 0, 0, '0');
    press(OP_WRITE, 0, 42, '0'); -- slot 0 empty -> MISS
    assert misses = "00000001" report "FAIL: first write should miss" severity error;
    press(OP_READ, 0, 0, '0'); -- same block again -> HIT
    assert hits = "00000001" report "FAIL: second access should hit" severity error;
    assert dout = "0101010" report "FAIL: read value should be 42" severity error;
    press(OP_WRITE, 1, 17, '0'); -- block 1 -> slot 1 -> MISS
    press(OP_READ, 2, 0, '0'); -- block 2 has no value (empty), slot 2 -> MISS
    press(OP_LEAK, 0, 0, '0');
    press(OP_OVER, 0, 0, '0');
    press(OP_READ, 0, 0, '0'); -- HIT again
    press(OP_FREE, 0, 0, '0');
    press(OP_FREE, 0, 0, '0');
    press(OP_MISS, 0, 0, '0'); -- thrashing on top of the story
    press(OP_NOP, 0, 0, '1'); -- Reset button
    report "Simulation finished: sim_log.txt written" severity note;
    done <= true;
    wait;
  end process;

end sim;
