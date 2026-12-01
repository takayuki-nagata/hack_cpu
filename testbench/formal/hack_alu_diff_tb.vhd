-- Differential testbench comparing rtl/hack/alu.vhd against Lean 4 golden vectors.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use std.textio.all;

entity hack_alu_diff_tb is
end hack_alu_diff_tb;

architecture behavior of hack_alu_diff_tb is
    component alu
        Port ( X  : in  STD_LOGIC_VECTOR (15 downto 0);
               Y  : in  STD_LOGIC_VECTOR (15 downto 0);
               O  : out STD_LOGIC_VECTOR (15 downto 0);
               zx : in  STD_LOGIC;
               nx : in  STD_LOGIC;
               zy : in  STD_LOGIC;
               ny : in  STD_LOGIC;
               f  : in  STD_LOGIC;
               no : in  STD_LOGIC;
               zr : out STD_LOGIC;
               ng : out STD_LOGIC);
    end component;

    signal X, Y, O : std_logic_vector(15 downto 0) := (others => '0');
    signal zx, nx, zy, ny, f, no : std_logic := '0';
    signal zr, ng : std_logic;
begin
    uut : alu
        port map (
            X => X, Y => Y, O => O,
            zx => zx, nx => nx, zy => zy, ny => ny, f => f, no => no,
            zr => zr, ng => ng
        );

    stim_proc : process
        file vec_file : text open read_mode is "build_formal/hack_alu.vec";
        variable l        : line;
        variable v_x      : std_logic_vector(15 downto 0);
        variable v_y      : std_logic_vector(15 downto 0);
        variable v_c      : std_logic_vector(0 to 5);
        variable exp_o    : std_logic_vector(15 downto 0);
        variable exp_zr   : std_logic;
        variable exp_ng    : std_logic;
        variable hdr_tag   : string(1 to 2);
        variable exp_count : integer := 0;
        variable count     : integer := 0;
        variable failures  : integer := 0;
    begin
        assert not endfile(vec_file)
            report "FAIL: hack_alu.vec is empty (missing V1 header)"
            severity failure;
        readline(vec_file, l);
        read(l, hdr_tag);
        read(l, exp_count);
        assert hdr_tag = "V1" and exp_count > 0 and l'length = 0
            report "FAIL: hack_alu.vec has invalid header"
            severity failure;

        while not endfile(vec_file) loop
            readline(vec_file, l);
            if l'length > 0 then
                hread(l, v_x);
                hread(l, v_y);
                read(l, v_c);
                hread(l, exp_o);
                read(l, exp_zr);
                read(l, exp_ng);
                assert l'length = 0
                    report "FAIL: unexpected trailing columns at line " & integer'image(count + 1)
                    severity failure;

                X  <= v_x;
                Y  <= v_y;
                zx <= v_c(0);
                nx <= v_c(1);
                zy <= v_c(2);
                ny <= v_c(3);
                f  <= v_c(4);
                no <= v_c(5);

                wait for 1 ns;
                count := count + 1;

                if O /= exp_o or zr /= exp_zr or ng /= exp_ng then
                    report "MISMATCH at line " & integer'image(count) &
                           " X=" & to_hstring(v_x) & " Y=" & to_hstring(v_y) &
                           " c=" & to_string(v_c) &
                           " | exp O=" & to_hstring(exp_o) & " zr=" & std_logic'image(exp_zr) & " ng=" & std_logic'image(exp_ng) &
                           " | got O=" & to_hstring(O) & " zr=" & std_logic'image(zr) & " ng=" & std_logic'image(ng)
                        severity error;
                    failures := failures + 1;
                end if;
            end if;
        end loop;

        assert count > 0 and count = exp_count
            report "FAIL: hack_alu_diff_tb vector count mismatch (expected " &
                   integer'image(exp_count) & ", read " & integer'image(count) & ")"
            severity failure;

        if failures = 0 then
            report "PASS: hack_alu_diff_tb matched Lean 4 golden model on all " &
                   integer'image(count) & " vectors.";
        else
            report "FAIL: hack_alu_diff_tb had " & integer'image(failures) &
                   " mismatches out of " & integer'image(count) & " vectors."
                severity failure;
        end if;
        wait;
    end process;
end behavior;
