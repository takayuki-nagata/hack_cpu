-- Differential testbench comparing rtl/rv32i/rv32i_decode.vhd against Lean 4 golden vectors.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use std.textio.all;

entity rv32i_decode_diff_tb is
end rv32i_decode_diff_tb;

architecture behavior of rv32i_decode_diff_tb is
    component rv32i_decode
        Port (
            instruction : in  std_logic_vector(31 downto 0);
            opcode      : out std_logic_vector(6 downto 0);
            rd          : out std_logic_vector(4 downto 0);
            funct3      : out std_logic_vector(2 downto 0);
            rs1         : out std_logic_vector(4 downto 0);
            rs2         : out std_logic_vector(4 downto 0);
            funct7      : out std_logic_vector(6 downto 0);
            imm         : out std_logic_vector(31 downto 0);
            csr_addr    : out std_logic_vector(11 downto 0);
            uimm        : out std_logic_vector(31 downto 0)
        );
    end component;

    signal instruction, imm, uimm : std_logic_vector(31 downto 0) := (others => '0');
    signal opcode, funct7 : std_logic_vector(6 downto 0);
    signal rd, rs1, rs2 : std_logic_vector(4 downto 0);
    signal funct3 : std_logic_vector(2 downto 0);
    signal csr_addr : std_logic_vector(11 downto 0);
begin
    uut : rv32i_decode
        port map (
            instruction => instruction, opcode => opcode, rd => rd, funct3 => funct3,
            rs1 => rs1, rs2 => rs2, funct7 => funct7, imm => imm,
            csr_addr => csr_addr, uimm => uimm
        );

    stim_proc : process
        file vec_file : text open read_mode is "build_formal/rv32i_decode.vec";
        variable l        : line;
        variable v_inst   : std_logic_vector(31 downto 0);
        variable exp_op   : std_logic_vector(6 downto 0);
        variable exp_rd   : std_logic_vector(4 downto 0);
        variable exp_f3   : std_logic_vector(2 downto 0);
        variable exp_rs1  : std_logic_vector(4 downto 0);
        variable exp_rs2  : std_logic_vector(4 downto 0);
        variable exp_f7   : std_logic_vector(6 downto 0);
        variable exp_imm  : std_logic_vector(31 downto 0);
        variable exp_csr  : std_logic_vector(11 downto 0);
        variable exp_uimm  : std_logic_vector(31 downto 0);
        variable hdr_tag   : string(1 to 2);
        variable exp_count : integer := 0;
        variable count     : integer := 0;
        variable failures  : integer := 0;
    begin
        assert not endfile(vec_file)
            report "FAIL: rv32i_decode.vec is empty (missing V1 header)"
            severity failure;
        readline(vec_file, l);
        read(l, hdr_tag);
        read(l, exp_count);
        assert hdr_tag = "V1" and exp_count > 0 and l'length = 0
            report "FAIL: rv32i_decode.vec has invalid header"
            severity failure;

        while not endfile(vec_file) loop
            readline(vec_file, l);
            if l'length > 0 then
                hread(l, v_inst);
                read(l, exp_op);
                read(l, exp_rd);
                read(l, exp_f3);
                read(l, exp_rs1);
                read(l, exp_rs2);
                read(l, exp_f7);
                hread(l, exp_imm);
                hread(l, exp_csr);
                hread(l, exp_uimm);
                assert l'length = 0
                    report "FAIL: unexpected trailing columns at line " & integer'image(count + 1)
                    severity failure;

                instruction <= v_inst;
                wait for 1 ns;
                count := count + 1;

                if opcode /= exp_op or rd /= exp_rd or funct3 /= exp_f3 or
                   rs1 /= exp_rs1 or rs2 /= exp_rs2 or funct7 /= exp_f7 or
                   imm /= exp_imm or csr_addr /= exp_csr or uimm /= exp_uimm then
                    if failures < 20 then
                        report "MISMATCH at line " & integer'image(count) &
                               " inst=" & to_hstring(v_inst) &
                               " | exp imm=" & to_hstring(exp_imm) & " csr=" & to_hstring(exp_csr) &
                               " | got imm=" & to_hstring(imm) & " csr=" & to_hstring(csr_addr)
                            severity error;
                    end if;
                    failures := failures + 1;
                end if;
            end if;
        end loop;

        assert count > 0 and count = exp_count
            report "FAIL: rv32i_decode_diff_tb vector count mismatch (expected " &
                   integer'image(exp_count) & ", read " & integer'image(count) & ")"
            severity failure;

        if failures = 0 then
            report "PASS: rv32i_decode_diff_tb matched Lean 4 golden model on all " &
                   integer'image(count) & " vectors.";
        else
            report "FAIL: rv32i_decode_diff_tb had " & integer'image(failures) &
                   " mismatches out of " & integer'image(count) & " vectors."
                severity failure;
        end if;
        wait;
    end process;
end behavior;
