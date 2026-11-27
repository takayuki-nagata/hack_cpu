-- Copyright 2026 Takayuki Nagata All Rights Reserved.
-- Hack-to-RV32I Micro-Op Translator Front-End

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.rv32i_types.all;

entity hack_translator is
    Port (
        instr_16     : in  std_logic_vector(15 downto 0);
        rs1          : out std_logic_vector(4 downto 0); -- Operand 1 (D = x2)
        rs2          : out std_logic_vector(4 downto 0); -- Operand 2 (A = x1)
        rd           : out std_logic_vector(4 downto 0);
        imm          : out std_logic_vector(31 downto 0);
        alu_op       : out std_logic_vector(3 downto 0);
        op_a_sel     : out std_logic_vector(1 downto 0); -- "00": D, "01": Y(A/M), "10": 0
        op_b_sel     : out std_logic_vector(1 downto 0); -- "00": Y(A/M), "01": imm, "10": D
        use_imm      : out std_logic;
        use_mem      : out std_logic; -- '1' if Y is Memory[x1]
        we_reg_a     : out std_logic; -- Write to A (x1)
        we_reg_d     : out std_logic; -- Write to D (x2)
        we_mem       : out std_logic; -- Write to Memory[x1]
        jump_cond    : out std_logic_vector(2 downto 0);
        is_c_instr   : out std_logic
    );
end hack_translator;

architecture Behavioral of hack_translator is
begin
    process(instr_16)
        variable c_code : std_logic_vector(5 downto 0);
        variable d_code : std_logic_vector(2 downto 0);
        variable a_bit  : std_logic;
    begin
        -- Default mappings: x1 = A, x2 = D (rs2 kept as x1 so data_addr / jump target stay A)
        rs1      <= "00010"; -- x2 (D)
        rs2      <= "00001"; -- x1 (A)
        rd       <= "00001";
        op_a_sel <= "00";    -- D
        op_b_sel <= "00";    -- Y (A or M)

        if instr_16(15) = '0' then
            -- A-Instruction: 0 vvvvvvvvvvvvvvv
            is_c_instr <= '0';
            imm        <= std_logic_vector(resize(unsigned(instr_16(14 downto 0)), 32));
            alu_op     <= ALU_COPY_B;
            op_b_sel   <= "01"; -- imm
            use_imm    <= '1';
            use_mem    <= '0';
            we_reg_a   <= '1';
            we_reg_d   <= '0';
            we_mem     <= '0';
            jump_cond  <= "000";
        else
            -- C-Instruction: 1xx a c1c2c3c4c5c6 d1d2d3 j1j2j3
            is_c_instr <= '1';
            a_bit      := instr_16(12);
            c_code     := instr_16(11 downto 6);
            d_code     := instr_16(5 downto 3);
            jump_cond  <= instr_16(2 downto 0);

            we_reg_a   <= d_code(2); -- d1 = A
            we_reg_d   <= d_code(1); -- d2 = D
            we_mem     <= d_code(0); -- d3 = M

            use_mem    <= a_bit;
            use_imm    <= '0';
            imm        <= (others => '0');

            case c_code is
                when "101010" => -- 0
                    alu_op   <= ALU_COPY_B;
                    op_b_sel <= "01";
                    use_imm  <= '1';
                    imm      <= x"00000000";

                when "111111" => -- 1
                    alu_op   <= ALU_COPY_B;
                    op_b_sel <= "01";
                    use_imm  <= '1';
                    imm      <= x"00000001";

                when "111010" => -- -1
                    alu_op   <= ALU_COPY_B;
                    op_b_sel <= "01";
                    use_imm  <= '1';
                    imm      <= x"FFFFFFFF";

                when "001100" => -- D
                    alu_op   <= ALU_COPY_A;
                    op_a_sel <= "00";

                when "110000" => -- A or M
                    alu_op   <= ALU_COPY_B;
                    op_b_sel <= "00";

                when "001101" => -- !D
                    alu_op   <= ALU_XOR;
                    op_a_sel <= "00"; -- D
                    op_b_sel <= "01"; -- imm (-1)
                    use_imm  <= '1';
                    imm      <= x"FFFFFFFF";

                when "110001" => -- !A or !M
                    alu_op   <= ALU_XOR;
                    op_a_sel <= "01"; -- Y (A or M)
                    op_b_sel <= "01"; -- imm (-1)
                    use_imm  <= '1';
                    imm      <= x"FFFFFFFF";

                when "001111" => -- -D
                    alu_op   <= ALU_SUB;
                    op_a_sel <= "10"; -- 0
                    op_b_sel <= "10"; -- D

                when "110011" => -- -A or -M
                    alu_op   <= ALU_SUB;
                    op_a_sel <= "10"; -- 0
                    op_b_sel <= "00"; -- Y (A or M)

                when "011111" => -- D+1
                    alu_op   <= ALU_ADD;
                    op_a_sel <= "00"; -- D
                    op_b_sel <= "01"; -- imm (+1)
                    use_imm  <= '1';
                    imm      <= x"00000001";

                when "110111" => -- A+1 or M+1
                    alu_op   <= ALU_ADD;
                    op_a_sel <= "01"; -- Y (A or M)
                    op_b_sel <= "01"; -- imm (+1)
                    use_imm  <= '1';
                    imm      <= x"00000001";

                when "001110" => -- D-1
                    alu_op   <= ALU_ADD;
                    op_a_sel <= "00"; -- D
                    op_b_sel <= "01"; -- imm (-1)
                    use_imm  <= '1';
                    imm      <= x"FFFFFFFF";

                when "110010" => -- A-1 or M-1
                    alu_op   <= ALU_ADD;
                    op_a_sel <= "01"; -- Y (A or M)
                    op_b_sel <= "01"; -- imm (-1)
                    use_imm  <= '1';
                    imm      <= x"FFFFFFFF";

                when "000010" => -- D+A or D+M
                    alu_op   <= ALU_ADD;
                    op_a_sel <= "00"; -- D
                    op_b_sel <= "00"; -- Y

                when "010011" => -- D-A or D-M
                    alu_op   <= ALU_SUB;
                    op_a_sel <= "00"; -- D
                    op_b_sel <= "00"; -- Y

                when "000111" => -- A-D or M-D
                    alu_op   <= ALU_SUB;
                    op_a_sel <= "01"; -- Y
                    op_b_sel <= "10"; -- D

                when "000000" => -- D&A or D&M
                    alu_op   <= ALU_AND;
                    op_a_sel <= "00"; -- D
                    op_b_sel <= "00"; -- Y

                when "010101" => -- D|A or D|M
                    alu_op   <= ALU_OR;
                    op_a_sel <= "00"; -- D
                    op_b_sel <= "00"; -- Y

                when others =>
                    alu_op   <= ALU_ADD;
            end case;
        end if;
    end process;
end Behavioral;
