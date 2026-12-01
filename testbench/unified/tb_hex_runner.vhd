-- Copyright 2026 Takayuki Nagata All Rights Reserved.
-- Architectural Compliance VHDL Memory Loader & Signature Dumper

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use std.textio.all;

entity tb_hex_runner is
    generic (
        HEX_FILE_NAME       : string  := "test.hex";
        SIGNATURE_FILE_NAME : string  := "signature.output";
        SIG_START_WORD      : integer := 0;
        SIG_END_WORD        : integer := 0;
        MAX_CYCLES          : integer := 100000
    );
end tb_hex_runner;

architecture behavior of tb_hex_runner is

    component unified_cpu
        Port (
            clk            : in  std_logic;
            reset          : in  std_logic;
            instr_in       : in  std_logic_vector(31 downto 0);
            data_in        : in  std_logic_vector(31 downto 0);
            pc_out         : out std_logic_vector(31 downto 0);
            data_addr      : out std_logic_vector(31 downto 0);
            data_out       : out std_logic_vector(31 downto 0);
            mem_write      : out std_logic;
            mem_wstrb      : out std_logic_vector(3 downto 0);
            active_mode    : out std_logic;
            timer_irq_in   : in  std_logic := '0';
            ext_irq_in     : in  std_logic := '0';
            sw_irq_in      : in  std_logic := '0'
        );
    end component;

    signal clk         : std_logic := '0';
    signal reset       : std_logic := '1';
    signal instr_in    : std_logic_vector(31 downto 0) := (others => '0');
    signal data_in     : std_logic_vector(31 downto 0) := (others => '0');
    signal pc_out      : std_logic_vector(31 downto 0);
    signal data_addr   : std_logic_vector(31 downto 0);
    signal data_out    : std_logic_vector(31 downto 0);
    signal mem_write   : std_logic;
    signal mem_wstrb   : std_logic_vector(3 downto 0);
    signal active_mode : std_logic;

    constant clk_period : time := 10 ns;

    -- 512KB RAM mapped at 0x80000000..0x8007FFFF (131072 x 32-bit words).
    -- Stored in a VHDL-2008 protected type (shared variable) instead of a 4M-bit
    -- std_logic signal array to avoid multi-gigabyte GHDL driver/event overhead.
    constant RAM_WORDS : integer := 131072;

    type ram_store_t is protected
        procedure load_hex (filename : in string);
        impure function read_word (idx : in integer) return std_logic_vector;
        procedure write_strobe (
            idx   : in integer;
            wdata : in std_logic_vector(31 downto 0);
            wstrb : in std_logic_vector(3 downto 0)
        );
        procedure dump_signature (
            filename   : in string;
            start_word : in integer;
            end_word   : in integer
        );
    end protected;

    type ram_store_t is protected body
        type ram_array_t is array (0 to RAM_WORDS - 1) of std_logic_vector(31 downto 0);
        variable mem : ram_array_t := (others => (others => '0'));

        procedure load_hex (filename : in string) is
            file hex_file        : text;
            variable file_status : file_open_status;
            variable l           : line;
            variable hex_val     : std_logic_vector(31 downto 0);
            variable load_idx    : integer := 0;
        begin
            file_open(file_status, hex_file, filename, read_mode);
            assert file_status = open_ok
                report "FAIL: tb_hex_runner could not open hex file: " & filename
                severity failure;

            while not endfile(hex_file) loop
                readline(hex_file, l);
                if l'length > 0 then
                    assert load_idx < RAM_WORDS
                        report "FAIL: tb_hex_runner hex image exceeds RAM capacity (" &
                               integer'image(RAM_WORDS) & " words)"
                        severity failure;
                    hread(l, hex_val);
                    mem(load_idx) := hex_val;
                    load_idx := load_idx + 1;
                end if;
            end loop;
            file_close(hex_file);

            assert load_idx > 0
                report "FAIL: tb_hex_runner loaded 0 words from hex file: " & filename
                severity failure;
        end procedure;

        impure function read_word (idx : in integer) return std_logic_vector is
        begin
            return mem(idx);
        end function;

        procedure write_strobe (
            idx   : in integer;
            wdata : in std_logic_vector(31 downto 0);
            wstrb : in std_logic_vector(3 downto 0)
        ) is
        begin
            if wstrb(0) = '1' then mem(idx)(7 downto 0)   := wdata(7 downto 0);   end if;
            if wstrb(1) = '1' then mem(idx)(15 downto 8)  := wdata(15 downto 8);  end if;
            if wstrb(2) = '1' then mem(idx)(23 downto 16) := wdata(23 downto 16); end if;
            if wstrb(3) = '1' then mem(idx)(31 downto 24) := wdata(31 downto 24); end if;
        end procedure;

        procedure dump_signature (
            filename   : in string;
            start_word : in integer;
            end_word   : in integer
        ) is
            file sig_file : text;
            variable l    : line;
        begin
            file_open(sig_file, filename, write_mode);
            for i in start_word to end_word - 1 loop
                hwrite(l, mem(i));
                writeline(sig_file, l);
            end loop;
            file_close(sig_file);
        end procedure;
    end protected body;

    shared variable ram_store : ram_store_t;
    signal ram_ver            : integer := 0;
    signal sim_finished       : boolean := false;

begin

    uut : unified_cpu
        port map (
            clk         => clk,
            reset       => reset,
            instr_in    => instr_in,
            data_in     => data_in,
            pc_out      => pc_out,
            data_addr   => data_addr,
            data_out    => data_out,
            mem_write   => mem_write,
            mem_wstrb   => mem_wstrb,
            active_mode => active_mode
        );

    -- Clock generator
    clk_process : process
    begin
        if sim_finished then
            wait;
        end if;
        clk <= '0';
        wait for clk_period / 2;
        clk <= '1';
        wait for clk_period / 2;
    end process;

    -- Combinational instruction fetch:
    --   0x00000000: lui  x1, 0x80000 (also latches RV32I mode in auto_mode_detector)
    --   0x00000004: jalr x0, x1, 0   (jump to 0x80000000)
    --   0x80000000..0x8007FFFF: RAM
    instr_read_proc : process(pc_out, ram_ver)
        variable word_idx : integer;
    begin
        if pc_out = x"00000000" then
            instr_in <= x"800000B7"; -- lui x1, 0x80000
        elsif pc_out = x"00000004" then
            instr_in <= x"00008067"; -- jalr x0, x1, 0
        elsif pc_out(31 downto 19) = "1000000000000" then
            word_idx := to_integer(unsigned(pc_out(18 downto 2)));
            instr_in <= ram_store.read_word(word_idx);
        else
            instr_in <= (others => '0');
        end if;
    end process;

    -- Combinational data read (single-cycle CPU semantics)
    data_read_proc : process(data_addr, ram_ver)
        variable word_idx : integer;
    begin
        if data_addr(31 downto 19) = "1000000000000" then
            word_idx := to_integer(unsigned(data_addr(18 downto 2)));
            data_in <= ram_store.read_word(word_idx);
        else
            data_in <= (others => '0');
        end if;
    end process;

    -- Synchronous data write + time-0 HEX loader
    ram_write_proc : process(clk)
        variable initialized : boolean := false;
        variable word_idx    : integer;
    begin
        if not initialized then
            ram_store.load_hex(HEX_FILE_NAME);
            initialized := true;
            ram_ver <= ram_ver + 1;
        elsif rising_edge(clk) then
            if reset = '0' and mem_write = '1' and data_addr(31 downto 19) = "1000000000000" then
                word_idx := to_integer(unsigned(data_addr(18 downto 2)));
                ram_store.write_strobe(word_idx, data_out, mem_wstrb);
                ram_ver <= ram_ver + 1;
            end if;
        end if;
    end process;

    -- Simulation Monitor & Signature Dump
    stim_proc : process
        variable cycle_count : integer := 0;
        variable halted_pass : boolean := false;
    begin
        reset <= '1';
        wait for clk_period * 2;
        reset <= '0';

        while cycle_count < MAX_CYCLES loop
            wait until falling_edge(clk);
            cycle_count := cycle_count + 1;

            if pc_out = x"00001000" then
                assert active_mode = '1'
                    report "FAIL: tb_hex_runner reached HALT_PASS while not in RV32I mode"
                    severity failure;
                halted_pass := true;
                exit;
            elsif pc_out = x"00002000" then
                report "FAIL: tb_hex_runner reached RVMODEL_HALT_FAIL at cycle " &
                       integer'image(cycle_count)
                    severity failure;
            end if;
        end loop;

        assert halted_pass
            report "FAIL: tb_hex_runner timed out after " & integer'image(MAX_CYCLES) &
                   " cycles without reaching RVMODEL_HALT_PASS (last PC=" &
                   to_hstring(pc_out) & ")"
            severity failure;

        assert SIG_END_WORD > SIG_START_WORD and SIG_START_WORD >= 0 and SIG_END_WORD <= RAM_WORDS
            report "FAIL: tb_hex_runner invalid signature range [" &
                   integer'image(SIG_START_WORD) & ", " & integer'image(SIG_END_WORD) & ")"
            severity failure;

        -- Dump Signature Memory Region [SIG_START_WORD, SIG_END_WORD)
        ram_store.dump_signature(SIGNATURE_FILE_NAME, SIG_START_WORD, SIG_END_WORD);

        report "PASS: tb_hex_runner reached RVMODEL_HALT_PASS in " &
               integer'image(cycle_count) & " cycles and dumped " &
               integer'image(SIG_END_WORD - SIG_START_WORD) & " signature words.";
        sim_finished <= true;
        wait;
    end process;

end behavior;
