-- Copyright 2026 Takayuki Nagata All Rights Reserved.
-- Unified CPU Core with First-Instruction Auto Mode Detection & Micro-Op Translation

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.rv32i_types.all;

entity unified_cpu is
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
        active_mode    : out std_logic; -- 0: Hack 16-bit, 1: RISC-V 32-bit
        timer_irq_in   : in  std_logic := '0';
        ext_irq_in     : in  std_logic := '0';
        sw_irq_in      : in  std_logic := '0'
    );
end unified_cpu;

architecture Behavioral of unified_cpu is

    component auto_mode_detector
        Port (
            clk           : in  std_logic;
            reset         : in  std_logic;
            first_instr   : in  std_logic_vector(31 downto 0);
            is_riscv_mode : out std_logic
        );
    end component;

    component hack_translator
        Port (
            instr_16     : in  std_logic_vector(15 downto 0);
            rs1          : out std_logic_vector(4 downto 0);
            rs2          : out std_logic_vector(4 downto 0);
            rd           : out std_logic_vector(4 downto 0);
            imm          : out std_logic_vector(31 downto 0);
            alu_op       : out std_logic_vector(3 downto 0);
            op_a_sel     : out std_logic_vector(1 downto 0);
            op_b_sel     : out std_logic_vector(1 downto 0);
            use_imm      : out std_logic;
            use_mem      : out std_logic;
            we_reg_a     : out std_logic;
            we_reg_d     : out std_logic;
            we_mem       : out std_logic;
            jump_cond    : out std_logic_vector(2 downto 0);
            is_c_instr   : out std_logic
        );
    end component;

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

    component rv32i_csrs
        Port (
            clk            : in  std_logic;
            reset          : in  std_logic;
            csr_addr       : in  std_logic_vector(11 downto 0);
            csr_wdata      : in  std_logic_vector(31 downto 0);
            csr_op         : in  std_logic_vector(2 downto 0);
            csr_rdata      : out std_logic_vector(31 downto 0);
            trap_entry     : in  std_logic;
            trap_cause     : in  std_logic_vector(31 downto 0);
            trap_pc        : in  std_logic_vector(31 downto 0);
            trap_val       : in  std_logic_vector(31 downto 0);
            trap_return    : in  std_logic;
            timer_irq_in   : in  std_logic;
            ext_irq_in     : in  std_logic;
            sw_irq_in      : in  std_logic;
            irq_pending    : out std_logic;
            irq_cause      : out std_logic_vector(31 downto 0);
            mtvec_out      : out std_logic_vector(31 downto 0);
            mepc_out       : out std_logic_vector(31 downto 0)
        );
    end component;

    component rv32i_regfile
        Port (
            clk      : in  std_logic;
            reset    : in  std_logic;
            we       : in  std_logic;
            rs1_addr : in  std_logic_vector(4 downto 0);
            rs2_addr : in  std_logic_vector(4 downto 0);
            rd_addr  : in  std_logic_vector(4 downto 0);
            wr_data  : in  std_logic_vector(31 downto 0);
            we2      : in  std_logic := '0';
            rd2_addr : in  std_logic_vector(4 downto 0) := (others => '0');
            wr2_data : in  std_logic_vector(31 downto 0) := (others => '0');
            rs1_data : out std_logic_vector(31 downto 0);
            rs2_data : out std_logic_vector(31 downto 0)
        );
    end component;

    component rv32i_alu
        Port (
            a       : in  std_logic_vector(31 downto 0);
            b       : in  std_logic_vector(31 downto 0);
            alu_op  : in  std_logic_vector(3 downto 0);
            result  : out std_logic_vector(31 downto 0);
            zero    : out std_logic
        );
    end component;

    -- Architecture Signals
    signal is_riscv_mode : std_logic;
    signal pc_reg        : std_logic_vector(31 downto 0) := (others => '0');
    signal next_pc       : std_logic_vector(31 downto 0);

    -- Hack Translator signals
    signal h_rs1        : std_logic_vector(4 downto 0);
    signal h_rs2        : std_logic_vector(4 downto 0);
    signal h_rd         : std_logic_vector(4 downto 0);
    signal h_imm        : std_logic_vector(31 downto 0);
    signal h_alu_op     : std_logic_vector(3 downto 0);
    signal h_op_a_sel   : std_logic_vector(1 downto 0);
    signal h_op_b_sel   : std_logic_vector(1 downto 0);
    signal h_use_imm    : std_logic;
    signal h_use_mem    : std_logic;
    signal h_we_reg_a   : std_logic;
    signal h_we_reg_d   : std_logic;
    signal h_we_mem     : std_logic;
    signal h_jump_cond  : std_logic_vector(2 downto 0);
    signal h_is_c_instr : std_logic;
    signal hack_res_32  : std_logic_vector(31 downto 0);

    -- RV32I Decoder signals
    signal rv_opcode    : std_logic_vector(6 downto 0);
    signal rv_rd        : std_logic_vector(4 downto 0);
    signal rv_funct3    : std_logic_vector(2 downto 0);
    signal rv_rs1       : std_logic_vector(4 downto 0);
    signal rv_rs2       : std_logic_vector(4 downto 0);
    signal rv_funct7    : std_logic_vector(6 downto 0);
    signal rv_imm       : std_logic_vector(31 downto 0);
    signal rv_csr_addr  : std_logic_vector(11 downto 0);
    signal rv_uimm      : std_logic_vector(31 downto 0);

    -- Register file control signals
    signal rf_rs1_addr  : std_logic_vector(4 downto 0);
    signal rf_rs2_addr  : std_logic_vector(4 downto 0);
    signal rf_rd_addr   : std_logic_vector(4 downto 0);
    signal rf_we        : std_logic;
    signal rf_wr_data   : std_logic_vector(31 downto 0);
    signal rf_we2       : std_logic;
    signal rf_rd2_addr  : std_logic_vector(4 downto 0);
    signal rf_wr2_data  : std_logic_vector(31 downto 0);
    signal rf_rs1_data  : std_logic_vector(31 downto 0);
    signal rf_rs2_data  : std_logic_vector(31 downto 0);

    -- ALU Signals
    signal alu_operand_a: std_logic_vector(31 downto 0);
    signal alu_operand_b: std_logic_vector(31 downto 0);
    signal alu_ctrl     : std_logic_vector(3 downto 0);
    signal alu_result   : std_logic_vector(31 downto 0);
    signal alu_zero     : std_logic;

    -- CSR & Trap Signals
    signal csr_rdata    : std_logic_vector(31 downto 0);
    signal csr_wdata    : std_logic_vector(31 downto 0);
    signal csr_op       : std_logic_vector(2 downto 0);
    signal trap_entry   : std_logic;
    signal trap_cause   : std_logic_vector(31 downto 0);
    signal trap_pc      : std_logic_vector(31 downto 0);
    signal trap_val     : std_logic_vector(31 downto 0);
    signal trap_return  : std_logic;
    signal irq_pending  : std_logic;
    signal irq_cause    : std_logic_vector(31 downto 0);
    signal mtvec_out    : std_logic_vector(31 downto 0);
    signal mepc_out     : std_logic_vector(31 downto 0);
    signal mem_wstrb_int: std_logic_vector(3 downto 0);
    signal is_ecall     : std_logic;
    signal is_ebreak    : std_logic;
    signal is_mret      : std_logic;

    -- RISC-V Branch Evaluation
    signal rv_branch_take : std_logic;

    -- Hack jump evaluation
    signal hack_jump_take : std_logic;

begin
    -- Sign-extend 16-bit Hack C-instruction result; keep 15-bit zero-extended A-instruction result
    hack_res_32 <= std_logic_vector(resize(signed(alu_result(15 downto 0)), 32)) when h_is_c_instr = '1' else alu_result;

    active_mode <= is_riscv_mode;
    pc_out      <= pc_reg;
    data_addr   <= alu_result when is_riscv_mode = '1' else rf_rs2_data;

    -- Sub-word Store Lane Replication (RV32I mode) / 16-bit sign-extended ALU output (Hack mode)
    process(is_riscv_mode, rv_opcode, rv_funct3, rf_rs2_data, hack_res_32)
    begin
        if is_riscv_mode = '1' then
            if rv_opcode = OPCODE_STORE then
                case rv_funct3 is
                    when FUNCT3_SB =>
                        data_out <= rf_rs2_data(7 downto 0) & rf_rs2_data(7 downto 0) &
                                    rf_rs2_data(7 downto 0) & rf_rs2_data(7 downto 0);
                    when FUNCT3_SH =>
                        data_out <= rf_rs2_data(15 downto 0) & rf_rs2_data(15 downto 0);
                    when others =>
                        data_out <= rf_rs2_data;
                end case;
            else
                data_out <= rf_rs2_data;
            end if;
        else
            data_out <= hack_res_32;
        end if;
    end process;

    -- Auto Mode Detector
    mode_det : auto_mode_detector
        port map (
            clk           => clk,
            reset         => reset,
            first_instr   => instr_in,
            is_riscv_mode => is_riscv_mode
        );

    -- Hack Translator (front-end for 16-bit instructions)
    hack_trans : hack_translator
        port map (
            instr_16   => instr_in(15 downto 0),
            rs1        => h_rs1,
            rs2        => h_rs2,
            rd         => h_rd,
            imm        => h_imm,
            alu_op     => h_alu_op,
            op_a_sel   => h_op_a_sel,
            op_b_sel   => h_op_b_sel,
            use_imm    => h_use_imm,
            use_mem    => h_use_mem,
            we_reg_a   => h_we_reg_a,
            we_reg_d   => h_we_reg_d,
            we_mem     => h_we_mem,
            jump_cond  => h_jump_cond,
            is_c_instr => h_is_c_instr
        );

    -- RISC-V Decoder (front-end for 32-bit instructions)
    rv_dec : rv32i_decode
        port map (
            instruction => instr_in,
            opcode      => rv_opcode,
            rd          => rv_rd,
            funct3      => rv_funct3,
            rs1         => rv_rs1,
            rs2         => rv_rs2,
            funct7      => rv_funct7,
            imm         => rv_imm,
            csr_addr    => rv_csr_addr,
            uimm        => rv_uimm
        );

    -- CSRs & Trap Unit
    csrs_inst : rv32i_csrs
        port map (
            clk          => clk,
            reset        => reset,
            csr_addr     => rv_csr_addr,
            csr_wdata    => csr_wdata,
            csr_op       => csr_op,
            csr_rdata    => csr_rdata,
            trap_entry   => trap_entry,
            trap_cause   => trap_cause,
            trap_pc      => trap_pc,
            trap_val     => trap_val,
            trap_return  => trap_return,
            timer_irq_in => timer_irq_in,
            ext_irq_in   => ext_irq_in,
            sw_irq_in    => sw_irq_in,
            irq_pending  => irq_pending,
            irq_cause    => irq_cause,
            mtvec_out    => mtvec_out,
            mepc_out     => mepc_out
        );

    -- System instruction decoding (requires rd = x0, rs1 = x0)
    is_ecall  <= '1' when (is_riscv_mode = '1' and rv_opcode = OPCODE_SYSTEM and rv_funct3 = FUNCT3_PRIV and rv_rd = "00000" and rv_rs1 = "00000" and rv_csr_addr = x"000") else '0';
    is_ebreak <= '1' when (is_riscv_mode = '1' and rv_opcode = OPCODE_SYSTEM and rv_funct3 = FUNCT3_PRIV and rv_rd = "00000" and rv_rs1 = "00000" and rv_csr_addr = x"001") else '0';
    is_mret   <= '1' when (is_riscv_mode = '1' and rv_opcode = OPCODE_SYSTEM and rv_funct3 = FUNCT3_PRIV and rv_rd = "00000" and rv_rs1 = "00000" and rv_csr_addr = x"302") else '0';

    csr_op    <= rv_funct3 when (is_riscv_mode = '1' and rv_opcode = OPCODE_SYSTEM and rv_funct3 /= "100") else "000";
    csr_wdata <= rv_uimm when (rv_funct3 = FUNCT3_CSRRWI or rv_funct3 = FUNCT3_CSRRSI or rv_funct3 = FUNCT3_CSRRCI) else rf_rs1_data;

    trap_entry <= irq_pending or is_ecall or is_ebreak when is_riscv_mode = '1' else '0';
    trap_pc    <= pc_reg;
    trap_val   <= (others => '0');
    trap_return<= is_mret when is_riscv_mode = '1' else '0';

    process(irq_pending, irq_cause, is_ecall, is_ebreak)
    begin
        if irq_pending = '1' then
            trap_cause <= irq_cause;
        elsif is_ecall = '1' then
            trap_cause <= x"0000000B";
        elsif is_ebreak = '1' then
            trap_cause <= x"00000003";
        else
            trap_cause <= (others => '0');
        end if;
    end process;

    -- Register File
    reg_file : rv32i_regfile
        port map (
            clk      => clk,
            reset    => reset,
            we       => rf_we,
            rs1_addr => rf_rs1_addr,
            rs2_addr => rf_rs2_addr,
            rd_addr  => rf_rd_addr,
            wr_data  => rf_wr_data,
            we2      => rf_we2,
            rd2_addr => rf_rd2_addr,
            wr2_data => rf_wr2_data,
            rs1_data => rf_rs1_data,
            rs2_data => rf_rs2_data
        );

    -- ALU
    main_alu : rv32i_alu
        port map (
            a       => alu_operand_a,
            b       => alu_operand_b,
            alu_op  => alu_ctrl,
            result  => alu_result,
            zero    => alu_zero
        );

    -- RISC-V Branch Evaluation
    process(rv_opcode, rv_funct3, alu_zero, rf_rs1_data, rf_rs2_data)
    begin
        rv_branch_take <= '0';
        if rv_opcode = OPCODE_BRANCH then
            case rv_funct3 is
                when FUNCT3_BEQ  => rv_branch_take <= alu_zero;
                when FUNCT3_BNE  => rv_branch_take <= not alu_zero;
                when FUNCT3_BLT  => if signed(rf_rs1_data) < signed(rf_rs2_data) then rv_branch_take <= '1'; end if;
                when FUNCT3_BGE  => if signed(rf_rs1_data) >= signed(rf_rs2_data) then rv_branch_take <= '1'; end if;
                when FUNCT3_BLTU => if unsigned(rf_rs1_data) < unsigned(rf_rs2_data) then rv_branch_take <= '1'; end if;
                when FUNCT3_BGEU => if unsigned(rf_rs1_data) >= unsigned(rf_rs2_data) then rv_branch_take <= '1'; end if;
                when others      => rv_branch_take <= '0';
            end case;
        end if;
    end process;

    -- Hack Jump Evaluation (evaluated on 16-bit Hack ALU result: j1=bit2=<0, j2=bit1==0, j3=bit0=>0)
    process(h_jump_cond, hack_res_32)
        variable is_neg  : boolean;
        variable is_zero : boolean;
    begin
        is_neg  := (hack_res_32(15) = '1');
        is_zero := (hack_res_32(15 downto 0) = x"0000");
        hack_jump_take <= '0';

        if h_jump_cond(2) = '1' and is_neg then
            hack_jump_take <= '1';
        elsif h_jump_cond(1) = '1' and is_zero then
            hack_jump_take <= '1';
        elsif h_jump_cond(0) = '1' and (not is_neg) and (not is_zero) then
            hack_jump_take <= '1';
        end if;
    end process;

    -- Register Address & Operand Muxing based on Execution Mode
    process(is_riscv_mode, reset, irq_pending, trap_entry, rv_rs1, rv_rs2, rv_rd, h_rs1, h_rs2, h_rd, h_we_reg_a, h_we_reg_d, h_we_mem, h_alu_op, h_op_a_sel, h_op_b_sel, alu_result, hack_res_32, data_in, rv_opcode, rv_imm, h_use_imm, h_imm, h_use_mem, rf_rs1_data, rf_rs2_data, rv_funct3, rv_funct7, pc_reg, csr_rdata)
        variable byte_sel : integer range 0 to 3;
        variable load_val : std_logic_vector(31 downto 0);
        variable hack_y   : std_logic_vector(31 downto 0);
    begin
        rf_we2      <= '0';
        rf_rd2_addr <= "00000";
        rf_wr2_data <= (others => '0');

        if is_riscv_mode = '1' then
            -- RISC-V Mode
            rf_rs1_addr <= rv_rs1;
            rf_rs2_addr <= rv_rs2;
            rf_rd_addr  <= rv_rd;
            
            -- ALU Operand Selection
            case rv_opcode is
                when OPCODE_AUIPC =>
                    alu_operand_a <= pc_reg;
                    alu_operand_b <= rv_imm;
                    alu_ctrl      <= ALU_ADD;
                when OPCODE_LUI =>
                    alu_operand_a <= x"00000000";
                    alu_operand_b <= rv_imm;
                    alu_ctrl      <= ALU_COPY_B;
                when OPCODE_I_TYPE =>
                    alu_operand_a <= rf_rs1_data;
                    alu_operand_b <= rv_imm;
                    case rv_funct3 is
                        when FUNCT3_ADD_SUB => alu_ctrl <= ALU_ADD;
                        when FUNCT3_SLL     => alu_ctrl <= ALU_SLL;
                        when FUNCT3_SLT     => alu_ctrl <= ALU_SLT;
                        when FUNCT3_SLTU    => alu_ctrl <= ALU_SLTU;
                        when FUNCT3_XOR     => alu_ctrl <= ALU_XOR;
                        when FUNCT3_SRL_SRA =>
                            if rv_funct7(5) = '1' then alu_ctrl <= ALU_SRA; else alu_ctrl <= ALU_SRL; end if;
                        when FUNCT3_OR      => alu_ctrl <= ALU_OR;
                        when FUNCT3_AND     => alu_ctrl <= ALU_AND;
                        when others         => alu_ctrl <= ALU_ADD;
                    end case;
                when OPCODE_LOAD | OPCODE_STORE | OPCODE_JALR =>
                    alu_operand_a <= rf_rs1_data;
                    alu_operand_b <= rv_imm;
                    alu_ctrl      <= ALU_ADD;
                when OPCODE_R_TYPE =>
                    alu_operand_a <= rf_rs1_data;
                    alu_operand_b <= rf_rs2_data;
                    case rv_funct3 is
                        when FUNCT3_ADD_SUB =>
                            if rv_funct7(5) = '1' then alu_ctrl <= ALU_SUB; else alu_ctrl <= ALU_ADD; end if;
                        when FUNCT3_SLL     => alu_ctrl <= ALU_SLL;
                        when FUNCT3_SLT     => alu_ctrl <= ALU_SLT;
                        when FUNCT3_SLTU    => alu_ctrl <= ALU_SLTU;
                        when FUNCT3_XOR     => alu_ctrl <= ALU_XOR;
                        when FUNCT3_SRL_SRA =>
                            if rv_funct7(5) = '1' then alu_ctrl <= ALU_SRA; else alu_ctrl <= ALU_SRL; end if;
                        when FUNCT3_OR      => alu_ctrl <= ALU_OR;
                        when FUNCT3_AND     => alu_ctrl <= ALU_AND;
                        when others         => alu_ctrl <= ALU_ADD;
                    end case;
                when OPCODE_BRANCH =>
                    alu_operand_a <= rf_rs1_data;
                    alu_operand_b <= rf_rs2_data;
                    alu_ctrl      <= ALU_SUB;
                when others =>
                    alu_operand_a <= rf_rs1_data;
                    alu_operand_b <= rf_rs2_data;
                    alu_ctrl      <= ALU_ADD;
            end case;

            -- Sub-word Load Steering
            byte_sel := to_integer(unsigned(alu_result(1 downto 0)));
            case rv_funct3 is
                when "000" => -- LB
                    case byte_sel is
                        when 0 => load_val := std_logic_vector(resize(signed(data_in(7 downto 0)), 32));
                        when 1 => load_val := std_logic_vector(resize(signed(data_in(15 downto 8)), 32));
                        when 2 => load_val := std_logic_vector(resize(signed(data_in(23 downto 16)), 32));
                        when 3 => load_val := std_logic_vector(resize(signed(data_in(31 downto 24)), 32));
                    end case;
                when "100" => -- LBU
                    case byte_sel is
                        when 0 => load_val := x"000000" & data_in(7 downto 0);
                        when 1 => load_val := x"000000" & data_in(15 downto 8);
                        when 2 => load_val := x"000000" & data_in(23 downto 16);
                        when 3 => load_val := x"000000" & data_in(31 downto 24);
                    end case;
                when "001" => -- LH
                    if alu_result(1) = '0' then
                        load_val := std_logic_vector(resize(signed(data_in(15 downto 0)), 32));
                    else
                        load_val := std_logic_vector(resize(signed(data_in(31 downto 16)), 32));
                    end if;
                when "101" => -- LHU
                    if alu_result(1) = '0' then
                        load_val := x"0000" & data_in(15 downto 0);
                    else
                        load_val := x"0000" & data_in(31 downto 16);
                    end if;
                when others => -- LW
                    load_val := data_in;
            end case;

            -- Writeback & Memory Write (suppressed on trap_entry / reset / irq_pending)
            if trap_entry = '1' then
                rf_we       <= '0';
                rf_wr_data  <= (others => '0');
            else
                case rv_opcode is
                    when OPCODE_R_TYPE =>
                        if rv_funct7 = "0000000" or
                           (rv_funct7 = "0100000" and (rv_funct3 = FUNCT3_ADD_SUB or rv_funct3 = FUNCT3_SRL_SRA)) then
                            rf_we       <= '1';
                            rf_wr_data  <= alu_result;
                        else
                            rf_we       <= '0';
                            rf_wr_data  <= (others => '0');
                        end if;
                    when OPCODE_I_TYPE =>
                        if (rv_funct3 = FUNCT3_SLL and rv_funct7 /= "0000000") or
                           (rv_funct3 = FUNCT3_SRL_SRA and rv_funct7 /= "0000000" and rv_funct7 /= "0100000") then
                            rf_we       <= '0';
                            rf_wr_data  <= (others => '0');
                        else
                            rf_we       <= '1';
                            rf_wr_data  <= alu_result;
                        end if;
                    when OPCODE_LUI | OPCODE_AUIPC =>
                        rf_we       <= '1';
                        rf_wr_data  <= alu_result;
                    when OPCODE_LOAD =>
                        if rv_funct3 = FUNCT3_LB or rv_funct3 = FUNCT3_LH or rv_funct3 = FUNCT3_LW or
                           rv_funct3 = FUNCT3_LBU or rv_funct3 = FUNCT3_LHU then
                            rf_we       <= '1';
                            rf_wr_data  <= load_val;
                        else
                            rf_we       <= '0';
                            rf_wr_data  <= (others => '0');
                        end if;
                    when OPCODE_JAL =>
                        rf_we       <= '1';
                        rf_wr_data  <= std_logic_vector(unsigned(pc_reg) + 4);
                    when OPCODE_JALR =>
                        if rv_funct3 = "000" then
                            rf_we       <= '1';
                            rf_wr_data  <= std_logic_vector(unsigned(pc_reg) + 4);
                        else
                            rf_we       <= '0';
                            rf_wr_data  <= (others => '0');
                        end if;
                    when OPCODE_SYSTEM =>
                        if rv_funct3 /= FUNCT3_PRIV and rv_funct3 /= "100" then
                            rf_we       <= '1';
                            rf_wr_data  <= csr_rdata;
                        else
                            rf_we       <= '0';
                            rf_wr_data  <= (others => '0');
                        end if;
                    when others =>
                        rf_we       <= '0';
                        rf_wr_data  <= (others => '0');
                end case;
            end if;

            if reset = '0' and irq_pending = '0' and rv_opcode = OPCODE_STORE then
                case rv_funct3 is
                    when FUNCT3_SB =>
                        case alu_result(1 downto 0) is
                            when "00"   => mem_wstrb_int <= "0001";
                            when "01"   => mem_wstrb_int <= "0010";
                            when "10"   => mem_wstrb_int <= "0100";
                            when others => mem_wstrb_int <= "1000";
                        end case;
                    when FUNCT3_SH =>
                        if alu_result(1) = '0' then
                            mem_wstrb_int <= "0011";
                        else
                            mem_wstrb_int <= "1100";
                        end if;
                    when FUNCT3_SW =>
                        mem_wstrb_int <= "1111";
                    when others =>
                        mem_wstrb_int <= "0000";
                end case;
            else
                mem_wstrb_int <= "0000";
            end if;

        else
            -- Hack Mode (16-bit Translation Mode)
            rf_rs1_addr <= h_rs1; -- x2 (D)
            rf_rs2_addr <= h_rs2; -- x1 (A)

            -- Dual write ports support simultaneous A & D writes (e.g. AD=..., AMD=...)
            rf_rd_addr  <= "00001"; -- x1 (A)
            rf_we       <= h_we_reg_a;
            rf_wr_data  <= hack_res_32;

            rf_rd2_addr <= "00010"; -- x2 (D)
            rf_we2      <= h_we_reg_d;
            rf_wr2_data <= hack_res_32;

            if h_use_mem = '1' then
                hack_y := data_in;
            else
                hack_y := rf_rs2_data; -- A
            end if;

            case h_op_a_sel is
                when "01"   => alu_operand_a <= hack_y;
                when "10"   => alu_operand_a <= (others => '0');
                when others => alu_operand_a <= rf_rs1_data; -- D
            end case;

            case h_op_b_sel is
                when "01"   => alu_operand_b <= h_imm;
                when "10"   => alu_operand_b <= rf_rs1_data; -- D
                when others => alu_operand_b <= hack_y;
            end case;

            alu_ctrl <= h_alu_op;
            if reset = '0' and h_we_mem = '1' then
                mem_wstrb_int <= "0011";
            else
                mem_wstrb_int <= "0000";
            end if;
        end if;
    end process;

    mem_wstrb <= mem_wstrb_int;
    mem_write <= '1' when mem_wstrb_int /= "0000" else '0';

    -- Next PC Logic
    process(pc_reg, is_riscv_mode, rv_opcode, rv_funct3, rv_branch_take, rv_imm, rf_rs1_data, hack_jump_take, rf_rs2_data, trap_entry, mtvec_out, is_mret, mepc_out)
    begin
        if is_riscv_mode = '1' then
            if trap_entry = '1' then
                next_pc <= mtvec_out;
            elsif is_mret = '1' then
                next_pc <= mepc_out;
            elsif rv_opcode = OPCODE_JAL then
                next_pc <= std_logic_vector(unsigned(pc_reg) + unsigned(rv_imm));
            elsif rv_opcode = OPCODE_JALR and rv_funct3 = "000" then
                next_pc <= std_logic_vector((unsigned(rf_rs1_data) + unsigned(rv_imm)) and x"FFFFFFFE");
            elsif rv_branch_take = '1' then
                next_pc <= std_logic_vector(unsigned(pc_reg) + unsigned(rv_imm));
            else
                next_pc <= std_logic_vector(unsigned(pc_reg) + 4);
            end if;
        else
            if hack_jump_take = '1' then
                next_pc <= "000000000000000" & rf_rs2_data(15 downto 0) & '0'; -- Byte-addressed Hack jump target: (A[15:0]) << 1
            else
                next_pc <= std_logic_vector(unsigned(pc_reg) + 2);
            end if;
        end if;
    end process;

    -- PC Update
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                pc_reg <= (others => '0');
            else
                pc_reg <= next_pc;
            end if;
        end if;
    end process;

end Behavioral;
