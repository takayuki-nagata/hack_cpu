-- Cycle-accurate differential testbench comparing rtl/unified/unified_cpu.vhd against Lean 4 golden trace.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use std.textio.all;

entity unified_cpu_diff_tb is
end unified_cpu_diff_tb;

architecture behavior of unified_cpu_diff_tb is
    component unified_cpu
        Port (
            clk          : in  std_logic;
            reset        : in  std_logic;
            instr_in     : in  std_logic_vector(31 downto 0);
            data_in      : in  std_logic_vector(31 downto 0);
            pc_out       : out std_logic_vector(31 downto 0);
            data_addr    : out std_logic_vector(31 downto 0);
            data_out     : out std_logic_vector(31 downto 0);
            mem_write    : out std_logic;
            mem_wstrb    : out std_logic_vector(3 downto 0);
            active_mode  : out std_logic;
            timer_irq_in : in  std_logic := '0';
            ext_irq_in   : in  std_logic := '0';
            sw_irq_in    : in  std_logic := '0'
        );
    end component;

    signal clk, reset : std_logic := '0';
    signal timer_irq, ext_irq, sw_irq : std_logic := '0';
    signal instr_in, data_in : std_logic_vector(31 downto 0) := (others => '0');
    signal pc_out, data_addr, data_out : std_logic_vector(31 downto 0);
    signal mem_write, active_mode : std_logic;
    signal mem_wstrb : std_logic_vector(3 downto 0);
begin
    uut : unified_cpu
        port map (
            clk => clk, reset => reset, instr_in => instr_in, data_in => data_in,
            pc_out => pc_out, data_addr => data_addr, data_out => data_out,
            mem_write => mem_write, mem_wstrb => mem_wstrb, active_mode => active_mode,
            timer_irq_in => timer_irq, ext_irq_in => ext_irq, sw_irq_in => sw_irq
        );

    stim_proc : process
        file vec_file : text open read_mode is "build_formal/unified_cpu.vec";
        variable l         : line;
        variable v_rst     : std_logic;
        variable v_tirq    : std_logic;
        variable v_eirq    : std_logic;
        variable v_sirq    : std_logic;
        variable v_inst    : std_logic_vector(31 downto 0);
        variable v_din     : std_logic_vector(31 downto 0);
        variable exp_mode  : std_logic;
        variable exp_pc    : std_logic_vector(31 downto 0);
        variable exp_addr  : std_logic_vector(31 downto 0);
        variable exp_dout  : std_logic_vector(31 downto 0);
        variable exp_mw    : std_logic;
        variable exp_wstrb : std_logic_vector(3 downto 0);
        variable hdr_tag   : string(1 to 2);
        variable exp_count : integer := 0;
        variable cycle     : integer := 0;
        variable failures  : integer := 0;
    begin
        assert not endfile(vec_file)
            report "FAIL: unified_cpu.vec is empty (missing V1 header)"
            severity failure;
        readline(vec_file, l);
        read(l, hdr_tag);
        read(l, exp_count);
        assert hdr_tag = "V1" and exp_count > 0 and l'length = 0
            report "FAIL: unified_cpu.vec has invalid header"
            severity failure;

        clk <= '0';
        wait for 1 ns;

        while not endfile(vec_file) loop
            readline(vec_file, l);
            if l'length > 0 then
                read(l, v_rst);
                read(l, v_tirq);
                read(l, v_eirq);
                read(l, v_sirq);
                hread(l, v_inst);
                hread(l, v_din);
                read(l, exp_mode);
                hread(l, exp_pc);
                hread(l, exp_addr);
                hread(l, exp_dout);
                read(l, exp_mw);
                read(l, exp_wstrb);
                assert l'length = 0
                    report "FAIL: unexpected trailing columns at cycle " & integer'image(cycle + 1)
                    severity failure;

                reset     <= v_rst;
                timer_irq <= v_tirq;
                ext_irq   <= v_eirq;
                sw_irq    <= v_sirq;
                instr_in  <= v_inst;
                data_in   <= v_din;

                wait for 4 ns;
                cycle := cycle + 1;

                if active_mode /= exp_mode or pc_out /= exp_pc or
                   data_addr /= exp_addr or data_out /= exp_dout or
                   mem_write /= exp_mw or mem_wstrb /= exp_wstrb then
                    if failures < 25 then
                        report "MISMATCH at cycle " & integer'image(cycle) &
                               " rst=" & std_logic'image(v_rst) &
                               " inst=" & to_hstring(v_inst) &
                               " | exp mode=" & std_logic'image(exp_mode) &
                               " pc=" & to_hstring(exp_pc) & " addr=" & to_hstring(exp_addr) &
                               " dout=" & to_hstring(exp_dout) & " mw=" & std_logic'image(exp_mw) &
                               " wstrb=" & to_string(exp_wstrb) &
                               " | got mode=" & std_logic'image(active_mode) &
                               " pc=" & to_hstring(pc_out) & " addr=" & to_hstring(data_addr) &
                               " dout=" & to_hstring(data_out) & " mw=" & std_logic'image(mem_write) &
                               " wstrb=" & to_string(mem_wstrb)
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

        assert cycle > 0 and cycle = exp_count
            report "FAIL: unified_cpu_diff_tb cycle count mismatch (expected " &
                   integer'image(exp_count) & ", read " & integer'image(cycle) & ")"
            severity failure;

        if failures = 0 then
            report "PASS: unified_cpu_diff_tb matched Lean 4 golden model on all " &
                   integer'image(cycle) & " cycles.";
        else
            report "FAIL: unified_cpu_diff_tb had " & integer'image(failures) &
                   " mismatches out of " & integer'image(cycle) & " cycles."
                severity failure;
        end if;
        wait;
    end process;
end behavior;
