-- Copyright 2026 Takayuki Nagata All Rights Reserved.
-- First-Instruction Auto Mode Detector for Hack-to-RV32I CPU

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.rv32i_types.all;

entity auto_mode_detector is
    Port (
        clk           : in  std_logic;
        reset         : in  std_logic;
        first_instr   : in  std_logic_vector(31 downto 0);
        is_riscv_mode : out std_logic
    );
end auto_mode_detector;

architecture Behavioral of auto_mode_detector is
    signal mode_latched : std_logic := '0';
    signal riscv_flag   : std_logic := '0';

    -- Canonical first-instruction RISC-V detection predicate matching Lean 4 `isRiscvFirstInstr`.
    -- Covers all 10 executable RV32I + Zicsr base opcodes (including OPCODE_SYSTEM).
    function is_riscv_first_instr(instr : std_logic_vector(31 downto 0)) return std_logic is
        variable opcode : std_logic_vector(6 downto 0);
    begin
        opcode := instr(6 downto 0);
        if instr(1 downto 0) = "11" and
           (opcode = OPCODE_R_TYPE or opcode = OPCODE_I_TYPE or
            opcode = OPCODE_LOAD   or opcode = OPCODE_STORE  or
            opcode = OPCODE_BRANCH or opcode = OPCODE_JAL    or
            opcode = OPCODE_JALR   or opcode = OPCODE_LUI    or
            opcode = OPCODE_AUIPC  or opcode = OPCODE_SYSTEM) then
            return '1';
        else
            return '0';
        end if;
    end function;
begin
    -- Combinational detection before latching, latched state thereafter
    process(first_instr, mode_latched, riscv_flag)
    begin
        if mode_latched = '1' then
            is_riscv_mode <= riscv_flag;
        else
            is_riscv_mode <= is_riscv_first_instr(first_instr);
        end if;
    end process;

    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                mode_latched <= '0';
                riscv_flag   <= '0';
            elsif mode_latched = '0' then
                riscv_flag   <= is_riscv_first_instr(first_instr);
                mode_latched <= '1';
            end if;
        end if;
    end process;
end Behavioral;
