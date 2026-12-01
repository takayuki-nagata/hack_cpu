-- Differential testbench comparing rtl/rv32i/rv32i_alu.vhd against Lean 4 golden vectors.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use std.textio.all;

entity rv32i_alu_diff_tb is
end rv32i_alu_diff_tb;

architecture behavior of rv32i_alu_diff_tb is
    component rv32i_alu
        Port (
            a      : in  std_logic_vector(31 downto 0);
            b      : in  std_logic_vector(31 downto 0);
            alu_op : in  std_logic_vector(3 downto 0);
            result : out std_logic_vector(31 downto 0);
            zero   : out std_logic
        );
    end component;

    signal a, b, result : std_logic_vector(31 downto 0) := (others => '0');
    signal alu_op : std_logic_vector(3 downto 0) := (others => '0');
    signal zero : std_logic;
begin
    uut : rv32i_alu
        port map (a => a, b => b, alu_op => alu_op, result => result, zero => zero);

    stim_proc : process
        file vec_file : text open read_mode is "build_formal/rv32i_alu.vec";
        variable l        : line;
        variable v_a      : std_logic_vector(31 downto 0);
        variable v_b      : std_logic_vector(31 downto 0);
        variable v_op     : std_logic_vector(3 downto 0);
        variable exp_res  : std_logic_vector(31 downto 0);
        variable exp_zero  : std_logic;
        variable hdr_tag   : string(1 to 2);
        variable exp_count : integer := 0;
        variable count     : integer := 0;
        variable failures  : integer := 0;
    begin
        assert not endfile(vec_file)
            report "FAIL: rv32i_alu.vec is empty (missing V1 header)"
            severity failure;
        readline(vec_file, l);
        read(l, hdr_tag);
        read(l, exp_count);
        assert hdr_tag = "V1" and exp_count > 0 and l'length = 0
            report "FAIL: rv32i_alu.vec has invalid header"
            severity failure;

        while not endfile(vec_file) loop
            readline(vec_file, l);
            if l'length > 0 then
                hread(l, v_a);
                hread(l, v_b);
                hread(l, v_op);
                hread(l, exp_res);
                read(l, exp_zero);
                assert l'length = 0
                    report "FAIL: unexpected trailing columns at line " & integer'image(count + 1)
                    severity failure;

                a <= v_a;
                b <= v_b;
                alu_op <= v_op;
                wait for 1 ns;
                count := count + 1;

                if result /= exp_res or zero /= exp_zero then
                    if failures < 20 then
                        report "MISMATCH at line " & integer'image(count) &
                               " a=" & to_hstring(v_a) & " b=" & to_hstring(v_b) & " op=" & to_hstring(v_op) &
                               " | exp res=" & to_hstring(exp_res) & " z=" & std_logic'image(exp_zero) &
                               " | got res=" & to_hstring(result) & " z=" & std_logic'image(zero)
                            severity error;
                    end if;
                    failures := failures + 1;
                end if;
            end if;
        end loop;

        assert count > 0 and count = exp_count
            report "FAIL: rv32i_alu_diff_tb vector count mismatch (expected " &
                   integer'image(exp_count) & ", read " & integer'image(count) & ")"
            severity failure;

        if failures = 0 then
            report "PASS: rv32i_alu_diff_tb matched Lean 4 golden model on all " &
                   integer'image(count) & " vectors.";
        else
            report "FAIL: rv32i_alu_diff_tb had " & integer'image(failures) &
                   " mismatches out of " & integer'image(count) & " vectors."
                severity failure;
        end if;
        wait;
    end process;
end behavior;
