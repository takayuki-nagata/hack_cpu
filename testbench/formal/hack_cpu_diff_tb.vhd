-- Cycle-accurate differential testbench comparing rtl/hack/cpu.vhd against Lean 4 golden trace.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use std.textio.all;

entity hack_cpu_diff_tb is
end hack_cpu_diff_tb;

architecture behavior of hack_cpu_diff_tb is
    component cpu
        Port ( inM         : in  STD_LOGIC_VECTOR (15 downto 0);
               instruction : in  STD_LOGIC_VECTOR (15 downto 0);
               reset       : in  STD_LOGIC;
               outM        : out STD_LOGIC_VECTOR (15 downto 0);
               writeM      : out STD_LOGIC;
               addressM    : out STD_LOGIC_VECTOR (14 downto 0);
               pc          : out STD_LOGIC_VECTOR (14 downto 0);
               clk         : in  STD_LOGIC);
    end component;

    signal inM         : std_logic_vector(15 downto 0) := (others => '0');
    signal instruction : std_logic_vector(15 downto 0) := (others => '0');
    signal reset       : std_logic := '0';
    signal clk         : std_logic := '0';
    signal outM        : std_logic_vector(15 downto 0);
    signal writeM      : std_logic;
    signal addressM    : std_logic_vector(14 downto 0);
    signal pc          : std_logic_vector(14 downto 0);
begin
    uut : cpu
        port map (
            inM         => inM,
            instruction => instruction,
            reset       => reset,
            outM        => outM,
            writeM      => writeM,
            addressM    => addressM,
            pc          => pc,
            clk         => clk
        );

    stim_proc : process
        file vec_file : text open read_mode is "build_formal/hack_cpu.vec";
        variable l          : line;
        variable v_rst      : std_logic;
        variable v_inst     : std_logic_vector(15 downto 0);
        variable v_inM      : std_logic_vector(15 downto 0);
        variable exp_outM   : std_logic_vector(15 downto 0);
        variable exp_writeM : std_logic;
        variable exp_addrM  : std_logic_vector(14 downto 0);
        variable exp_pc     : std_logic_vector(14 downto 0);
        variable hdr_tag    : string(1 to 2);
        variable exp_count  : integer := 0;
        variable cycle      : integer := 0;
        variable failures   : integer := 0;
    begin
        assert not endfile(vec_file)
            report "FAIL: hack_cpu.vec is empty (missing V1 header)"
            severity failure;
        readline(vec_file, l);
        read(l, hdr_tag);
        read(l, exp_count);
        assert hdr_tag = "V1" and exp_count > 0 and l'length = 0
            report "FAIL: hack_cpu.vec has invalid header"
            severity failure;

        clk <= '0';
        wait for 1 ns;

        while not endfile(vec_file) loop
            readline(vec_file, l);
            if l'length > 0 then
                read(l, v_rst);
                hread(l, v_inst);
                hread(l, v_inM);
                hread(l, exp_outM);
                read(l, exp_writeM);
                read(l, exp_addrM);
                read(l, exp_pc);
                assert l'length = 0
                    report "FAIL: unexpected trailing columns at cycle " & integer'image(cycle + 1)
                    severity failure;

                reset       <= v_rst;
                instruction <= v_inst;
                inM         <= v_inM;

                -- Wait for combinational outputs to settle before rising clock edge
                wait for 4 ns;
                cycle := cycle + 1;

                if outM /= exp_outM or writeM /= exp_writeM or
                   addressM /= exp_addrM or pc /= exp_pc then
                    report "MISMATCH at cycle " & integer'image(cycle) &
                           " rst=" & std_logic'image(v_rst) &
                           " inst=" & to_hstring(v_inst) & " inM=" & to_hstring(v_inM) &
                           " | exp outM=" & to_hstring(exp_outM) & " wM=" & std_logic'image(exp_writeM) &
                           " addrM=" & to_string(exp_addrM) & " pc=" & to_string(exp_pc) &
                           " | got outM=" & to_hstring(outM) & " wM=" & std_logic'image(writeM) &
                           " addrM=" & to_string(addressM) & " pc=" & to_string(pc)
                        severity error;
                    failures := failures + 1;
                end if;

                -- Rising edge updates synchronous registers (A_reg, D_reg, PC_reg)
                clk <= '1';
                wait for 5 ns;
                clk <= '0';
                wait for 1 ns;
            end if;
        end loop;

        assert cycle > 0 and cycle = exp_count
            report "FAIL: hack_cpu_diff_tb cycle count mismatch (expected " &
                   integer'image(exp_count) & ", read " & integer'image(cycle) & ")"
            severity failure;

        if failures = 0 then
            report "PASS: hack_cpu_diff_tb matched Lean 4 golden model on all " &
                   integer'image(cycle) & " cycles.";
        else
            report "FAIL: hack_cpu_diff_tb had " & integer'image(failures) &
                   " mismatches out of " & integer'image(cycle) & " cycles."
                severity failure;
        end if;
        wait;
    end process;
end behavior;
