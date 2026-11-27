-- Differential testbench comparing rtl/hack/decode.vhd against Lean 4 golden vectors.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use std.textio.all;

entity hack_decode_diff_tb is
end hack_decode_diff_tb;

architecture behavior of hack_decode_diff_tb is
    component decode
        Port ( instruction : in  STD_LOGIC_VECTOR (15 downto 0);
               i           : out STD_LOGIC;
               v           : out STD_LOGIC_VECTOR (14 downto 0);
               a           : out STD_LOGIC;
               c           : out STD_LOGIC_VECTOR (0 to 5);
               d           : out STD_LOGIC_VECTOR (0 to 2);
               j           : out STD_LOGIC_VECTOR (0 to 2));
    end component;

    signal instruction : std_logic_vector(15 downto 0) := (others => '0');
    signal i, a : std_logic;
    signal v : std_logic_vector(14 downto 0);
    signal c : std_logic_vector(0 to 5);
    signal d, j : std_logic_vector(0 to 2);
begin
    uut : decode
        port map (
            instruction => instruction,
            i => i, v => v, a => a, c => c, d => d, j => j
        );

    stim_proc : process
        file vec_file : text open read_mode is "build_formal/hack_decode.vec";
        variable l        : line;
        variable v_inst   : std_logic_vector(15 downto 0);
        variable exp_i    : std_logic;
        variable exp_v    : std_logic_vector(14 downto 0);
        variable exp_a    : std_logic;
        variable exp_c    : std_logic_vector(0 to 5);
        variable exp_d    : std_logic_vector(0 to 2);
        variable exp_j    : std_logic_vector(0 to 2);
        variable count    : integer := 0;
        variable failures : integer := 0;
    begin
        while not endfile(vec_file) loop
            readline(vec_file, l);
            if l'length > 0 then
                hread(l, v_inst);
                read(l, exp_i);
                read(l, exp_v);
                read(l, exp_a);
                read(l, exp_c);
                read(l, exp_d);
                read(l, exp_j);

                instruction <= v_inst;
                wait for 1 ns;
                count := count + 1;

                if i /= exp_i or v /= exp_v or a /= exp_a or
                   c /= exp_c or d /= exp_d or j /= exp_j then
                    report "MISMATCH at line " & integer'image(count) &
                           " inst=" & to_hstring(v_inst) &
                           " | exp i=" & std_logic'image(exp_i) & " a=" & std_logic'image(exp_a) &
                           " c=" & to_string(exp_c) & " d=" & to_string(exp_d) & " j=" & to_string(exp_j) &
                           " | got i=" & std_logic'image(i) & " a=" & std_logic'image(a) &
                           " c=" & to_string(c) & " d=" & to_string(d) & " j=" & to_string(j)
                        severity error;
                    failures := failures + 1;
                end if;
            end if;
        end loop;

        if failures = 0 then
            report "PASS: hack_decode_diff_tb matched Lean 4 golden model on all " &
                   integer'image(count) & " vectors.";
        else
            report "FAIL: hack_decode_diff_tb had " & integer'image(failures) &
                   " mismatches out of " & integer'image(count) & " vectors."
                severity failure;
        end if;
        wait;
    end process;
end behavior;
