-- Cycle-accurate differential testbench comparing rtl/rv32i/rv32i_csrs.vhd against Lean 4 golden trace.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use std.textio.all;

entity rv32i_csrs_diff_tb is
end rv32i_csrs_diff_tb;

architecture behavior of rv32i_csrs_diff_tb is
    component rv32i_csrs
        Port (
            clk          : in  std_logic;
            reset        : in  std_logic;
            csr_addr     : in  std_logic_vector(11 downto 0);
            csr_wdata    : in  std_logic_vector(31 downto 0);
            csr_op       : in  std_logic_vector(2 downto 0);
            csr_rdata    : out std_logic_vector(31 downto 0);
            trap_entry   : in  std_logic;
            trap_cause   : in  std_logic_vector(31 downto 0);
            trap_pc      : in  std_logic_vector(31 downto 0);
            trap_val     : in  std_logic_vector(31 downto 0);
            trap_return  : in  std_logic;
            timer_irq_in : in  std_logic;
            ext_irq_in   : in  std_logic;
            sw_irq_in    : in  std_logic;
            irq_pending  : out std_logic;
            irq_cause    : out std_logic_vector(31 downto 0);
            mtvec_out    : out std_logic_vector(31 downto 0);
            mepc_out     : out std_logic_vector(31 downto 0)
        );
    end component;

    signal clk, reset : std_logic := '0';
    signal timer_irq, ext_irq, sw_irq : std_logic := '0';
    signal csr_op : std_logic_vector(2 downto 0) := (others => '0');
    signal csr_addr : std_logic_vector(11 downto 0) := (others => '0');
    signal csr_wdata, trap_cause, trap_pc, trap_val : std_logic_vector(31 downto 0) := (others => '0');
    signal trap_entry, trap_return : std_logic := '0';
    signal csr_rdata, irq_cause, mtvec_out, mepc_out : std_logic_vector(31 downto 0);
    signal irq_pending : std_logic;
begin
    uut : rv32i_csrs
        port map (
            clk => clk, reset => reset,
            csr_addr => csr_addr, csr_wdata => csr_wdata, csr_op => csr_op,
            csr_rdata => csr_rdata,
            trap_entry => trap_entry, trap_cause => trap_cause,
            trap_pc => trap_pc, trap_val => trap_val, trap_return => trap_return,
            timer_irq_in => timer_irq, ext_irq_in => ext_irq, sw_irq_in => sw_irq,
            irq_pending => irq_pending, irq_cause => irq_cause, mtvec_out => mtvec_out, mepc_out => mepc_out
        );

    stim_proc : process
        file vec_file : text open read_mode is "build_formal/rv32i_csrs.vec";
        variable l          : line;
        variable v_rst      : std_logic;
        variable v_tirq     : std_logic;
        variable v_eirq     : std_logic;
        variable v_sirq     : std_logic;
        variable v_op       : std_logic_vector(2 downto 0);
        variable v_addr     : std_logic_vector(11 downto 0);
        variable v_wdata    : std_logic_vector(31 downto 0);
        variable v_tentry   : std_logic;
        variable v_tcause   : std_logic_vector(31 downto 0);
        variable v_tpc      : std_logic_vector(31 downto 0);
        variable v_tval     : std_logic_vector(31 downto 0);
        variable v_tret     : std_logic;
        variable exp_rdata  : std_logic_vector(31 downto 0);
        variable exp_pend   : std_logic;
        variable exp_cause  : std_logic_vector(31 downto 0);
        variable exp_mtvec  : std_logic_vector(31 downto 0);
        variable exp_mepc   : std_logic_vector(31 downto 0);
        variable hdr_tag    : string(1 to 2);
        variable exp_count  : integer := 0;
        variable cycle      : integer := 0;
        variable failures   : integer := 0;
    begin
        assert not endfile(vec_file)
            report "FAIL: rv32i_csrs.vec is empty (missing V1 header)"
            severity failure;
        readline(vec_file, l);
        read(l, hdr_tag);
        read(l, exp_count);
        assert hdr_tag = "V1" and exp_count > 0 and l'length = 0
            report "FAIL: rv32i_csrs.vec has invalid header"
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
                read(l, v_op);
                hread(l, v_addr);
                hread(l, v_wdata);
                read(l, v_tentry);
                hread(l, v_tcause);
                hread(l, v_tpc);
                hread(l, v_tval);
                read(l, v_tret);
                hread(l, exp_rdata);
                read(l, exp_pend);
                hread(l, exp_cause);
                hread(l, exp_mtvec);
                hread(l, exp_mepc);
                assert l'length = 0
                    report "FAIL: unexpected trailing columns at cycle " & integer'image(cycle + 1)
                    severity failure;

                reset       <= v_rst;
                timer_irq   <= v_tirq;
                ext_irq     <= v_eirq;
                sw_irq      <= v_sirq;
                csr_op      <= v_op;
                csr_addr    <= v_addr;
                csr_wdata   <= v_wdata;
                trap_entry  <= v_tentry;
                trap_cause  <= v_tcause;
                trap_pc     <= v_tpc;
                trap_val    <= v_tval;
                trap_return <= v_tret;

                wait for 4 ns;
                cycle := cycle + 1;

                if csr_rdata /= exp_rdata or irq_pending /= exp_pend or
                   irq_cause /= exp_cause or
                   mtvec_out /= exp_mtvec or mepc_out /= exp_mepc then
                    if failures < 20 then
                        report "MISMATCH at cycle " & integer'image(cycle) &
                               " addr=" & to_hstring(v_addr) &
                               " | exp rdata=" & to_hstring(exp_rdata) &
                               " pend=" & std_logic'image(exp_pend) &
                               " cause=" & to_hstring(exp_cause) &
                               " mtvec=" & to_hstring(exp_mtvec) &
                               " mepc=" & to_hstring(exp_mepc) &
                               " | got rdata=" & to_hstring(csr_rdata) &
                               " pend=" & std_logic'image(irq_pending) &
                               " cause=" & to_hstring(irq_cause) &
                               " mtvec=" & to_hstring(mtvec_out) &
                               " mepc=" & to_hstring(mepc_out)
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
            report "FAIL: rv32i_csrs_diff_tb cycle count mismatch (expected " &
                   integer'image(exp_count) & ", read " & integer'image(cycle) & ")"
            severity failure;

        if failures = 0 then
            report "PASS: rv32i_csrs_diff_tb matched Lean 4 golden model on all " &
                   integer'image(cycle) & " cycles.";
        else
            report "FAIL: rv32i_csrs_diff_tb had " & integer'image(failures) &
                   " mismatches out of " & integer'image(cycle) & " cycles."
                severity failure;
        end if;
        wait;
    end process;
end behavior;
