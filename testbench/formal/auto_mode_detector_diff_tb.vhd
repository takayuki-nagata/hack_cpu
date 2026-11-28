-- Cycle-accurate differential testbench comparing rtl/unified/auto_mode_detector.vhd against Lean 4 golden trace.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use std.textio.all;

entity auto_mode_detector_diff_tb is
end auto_mode_detector_diff_tb;

architecture behavior of auto_mode_detector_diff_tb is
    component auto_mode_detector
        Port (
            clk           : in  std_logic;
            reset         : in  std_logic;
            first_instr   : in  std_logic_vector(31 downto 0);
            is_riscv_mode : out std_logic
        );
    end component;

    signal clk, reset : std_logic := '0';
    signal first_instr : std_logic_vector(31 downto 0) := (others => '0');
    signal is_riscv_mode : std_logic;
begin
    uut : auto_mode_detector
        port map (
            clk => clk, reset => reset,
            first_instr => first_instr, is_riscv_mode => is_riscv_mode
        );

    stim_proc : process
        file vec_file : text open read_mode is "build_formal/auto_mode_detector.vec";
        variable l        : line;
        variable v_rst    : std_logic;
        variable v_inst   : std_logic_vector(31 downto 0);
        variable exp_mode : std_logic;
        variable cycle    : integer := 0;
        variable failures : integer := 0;
    begin
        clk <= '0';
        wait for 1 ns;

        while not endfile(vec_file) loop
            readline(vec_file, l);
            if l'length > 0 then
                read(l, v_rst);
                hread(l, v_inst);
                read(l, exp_mode);

                reset       <= v_rst;
                first_instr <= v_inst;

                wait for 4 ns;
                cycle := cycle + 1;

                if is_riscv_mode /= exp_mode then
                    if failures < 20 then
                        report "MISMATCH at cycle " & integer'image(cycle) &
                               " rst=" & std_logic'image(v_rst) &
                               " inst=" & to_hstring(v_inst) &
                               " | exp mode=" & std_logic'image(exp_mode) &
                               " | got mode=" & std_logic'image(is_riscv_mode)
                            severity error;
                    end if;
                    failures := failures + 1;
                end if;

                clk <= '1';
                wait for 5 ns;
                clk <= '0';
                wait for 1 ns;
            end if;
        end loop;

        if failures = 0 then
            report "PASS: auto_mode_detector_diff_tb matched Lean 4 golden model on all " &
                   integer'image(cycle) & " cycles.";
        else
            report "FAIL: auto_mode_detector_diff_tb had " & integer'image(failures) &
                   " mismatches out of " & integer'image(cycle) & " cycles."
                severity failure;
        end if;
        wait;
    end process;
end behavior;
