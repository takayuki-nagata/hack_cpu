import Std.Tactic.BVDecide
import HackCpuFormal.Rv32i.Alu

namespace HackCpuFormal.Rv32i

/-! ### 7-Bit Opcode & 3-Bit Funct3 Constants (`rtl/rv32i/rv32i_types.vhd`) -/

def OPCODE_R_TYPE : BitVec 7 := 0b0110011#7
def OPCODE_I_TYPE : BitVec 7 := 0b0010011#7
def OPCODE_LOAD   : BitVec 7 := 0b0000011#7
def OPCODE_STORE  : BitVec 7 := 0b0100011#7
def OPCODE_BRANCH : BitVec 7 := 0b1100011#7
def OPCODE_JAL    : BitVec 7 := 0b1101111#7
def OPCODE_JALR   : BitVec 7 := 0b1100111#7
def OPCODE_LUI    : BitVec 7 := 0b0110111#7
def OPCODE_AUIPC  : BitVec 7 := 0b0010111#7
def OPCODE_SYSTEM : BitVec 7 := 0b1110011#7
def OPCODE_FENCE  : BitVec 7 := 0b0001111#7

-- funct3 for System / CSR
def FUNCT3_PRIV   : BitVec 3 := 0b000#3
def FUNCT3_CSRRW  : BitVec 3 := 0b001#3
def FUNCT3_CSRRS  : BitVec 3 := 0b010#3
def FUNCT3_CSRRC  : BitVec 3 := 0b011#3
def FUNCT3_CSRRWI : BitVec 3 := 0b101#3
def FUNCT3_CSRRSI : BitVec 3 := 0b110#3
def FUNCT3_CSRRCI : BitVec 3 := 0b111#3

-- funct3 for ALU I-type / R-type
def FUNCT3_ADD_SUB : BitVec 3 := 0b000#3
def FUNCT3_SLL     : BitVec 3 := 0b001#3
def FUNCT3_SLT     : BitVec 3 := 0b010#3
def FUNCT3_SLTU    : BitVec 3 := 0b011#3
def FUNCT3_XOR     : BitVec 3 := 0b100#3
def FUNCT3_SRL_SRA : BitVec 3 := 0b101#3
def FUNCT3_OR      : BitVec 3 := 0b110#3
def FUNCT3_AND     : BitVec 3 := 0b111#3

-- funct3 for Branch
def FUNCT3_BEQ  : BitVec 3 := 0b000#3
def FUNCT3_BNE  : BitVec 3 := 0b001#3
def FUNCT3_BLT  : BitVec 3 := 0b100#3
def FUNCT3_BGE  : BitVec 3 := 0b101#3
def FUNCT3_BLTU : BitVec 3 := 0b110#3
def FUNCT3_BGEU : BitVec 3 := 0b111#3

-- funct3 for Load & Store
def FUNCT3_LB  : BitVec 3 := 0b000#3
def FUNCT3_LH  : BitVec 3 := 0b001#3
def FUNCT3_LW  : BitVec 3 := 0b010#3
def FUNCT3_LBU : BitVec 3 := 0b100#3
def FUNCT3_LHU : BitVec 3 := 0b101#3

def FUNCT3_SB  : BitVec 3 := 0b000#3
def FUNCT3_SH  : BitVec 3 := 0b001#3
def FUNCT3_SW  : BitVec 3 := 0b010#3

/-! ### Algebraic RV32I + Zicsr + Machine-Mode Instruction AST (All 46 Instructions) -/

/-- The 10 register-register R-type integer operations (`OPCODE_R_TYPE`). -/
inductive RegAluOp where
  | add | sub | sll | slt | sltu | xor | srl | sra | or | and
  deriving Repr, BEq, DecidableEq

def RegAluOp.toFunct7 : RegAluOp → BitVec 7
  | .sub | .sra => 0b0100000#7
  | _           => 0b0000000#7

def RegAluOp.toFunct3 : RegAluOp → BitVec 3
  | .add | .sub => FUNCT3_ADD_SUB
  | .sll        => FUNCT3_SLL
  | .slt        => FUNCT3_SLT
  | .sltu       => FUNCT3_SLTU
  | .xor        => FUNCT3_XOR
  | .srl | .sra => FUNCT3_SRL_SRA
  | .or         => FUNCT3_OR
  | .and        => FUNCT3_AND

def RegAluOp.toAluOp : RegAluOp → AluOp
  | .add  => .add
  | .sub  => .sub
  | .sll  => .sll
  | .slt  => .slt
  | .sltu => .sltu
  | .xor  => .xor
  | .srl  => .srl
  | .sra  => .sra
  | .or   => .or
  | .and  => .and

/-- The 9 register-immediate I-type integer operations (`OPCODE_I_TYPE`). -/
inductive ImmAluOp where
  | addi  (imm12 : BitVec 12)
  | slti  (imm12 : BitVec 12)
  | sltiu (imm12 : BitVec 12)
  | xori  (imm12 : BitVec 12)
  | ori   (imm12 : BitVec 12)
  | andi  (imm12 : BitVec 12)
  | slli  (shamt : BitVec 5)
  | srli  (shamt : BitVec 5)
  | srai  (shamt : BitVec 5)
  deriving Repr, BEq, DecidableEq

def ImmAluOp.toImm12 : ImmAluOp → BitVec 12
  | .addi  imm   => imm
  | .slti  imm   => imm
  | .sltiu imm   => imm
  | .xori  imm   => imm
  | .ori   imm   => imm
  | .andi  imm   => imm
  | .slli  shamt => 0b0000000#7 ++ shamt
  | .srli  shamt => 0b0000000#7 ++ shamt
  | .srai  shamt => 0b0100000#7 ++ shamt

def ImmAluOp.toFunct3 : ImmAluOp → BitVec 3
  | .addi  _ => FUNCT3_ADD_SUB
  | .slti  _ => FUNCT3_SLT
  | .sltiu _ => FUNCT3_SLTU
  | .xori  _ => FUNCT3_XOR
  | .ori   _ => FUNCT3_OR
  | .andi  _ => FUNCT3_AND
  | .slli  _ => FUNCT3_SLL
  | .srli  _ => FUNCT3_SRL_SRA
  | .srai  _ => FUNCT3_SRL_SRA

def ImmAluOp.toAluOp : ImmAluOp → AluOp
  | .addi  _ => .add
  | .slti  _ => .slt
  | .sltiu _ => .sltu
  | .xori  _ => .xor
  | .ori   _ => .or
  | .andi  _ => .and
  | .slli  _ => .sll
  | .srli  _ => .srl
  | .srai  _ => .sra

/-- The 5 RV32I load widths (`LB`, `LH`, `LW`, `LBU`, `LHU`). -/
inductive LoadWidth where
  | byte | half | word | byteU | halfU
  deriving Repr, BEq, DecidableEq

def LoadWidth.toFunct3 : LoadWidth → BitVec 3
  | .byte  => FUNCT3_LB
  | .half  => FUNCT3_LH
  | .word  => FUNCT3_LW
  | .byteU => FUNCT3_LBU
  | .halfU => FUNCT3_LHU

/-- The 3 RV32I store widths (`SB`, `SH`, `SW`). -/
inductive StoreWidth where
  | byte | half | word
  deriving Repr, BEq, DecidableEq

def StoreWidth.toFunct3 : StoreWidth → BitVec 3
  | .byte => FUNCT3_SB
  | .half => FUNCT3_SH
  | .word => FUNCT3_SW

/-- The 6 RV32I conditional branch comparisons (`BEQ`, `BNE`, `BLT`, `BGE`, `BLTU`, `BGEU`). -/
inductive BranchCond where
  | beq | bne | blt | bge | bltu | bgeu
  deriving Repr, BEq, DecidableEq

def BranchCond.toFunct3 : BranchCond → BitVec 3
  | .beq  => FUNCT3_BEQ
  | .bne  => FUNCT3_BNE
  | .blt  => FUNCT3_BLT
  | .bge  => FUNCT3_BGE
  | .bltu => FUNCT3_BLTU
  | .bgeu => FUNCT3_BGEU

/-- The 3 Zicsr atomic read-modify-write operations (`RW`, `RS`, `RC`). -/
inductive CsrRmwOp where
  | rw | rs | rc
  deriving Repr, BEq, DecidableEq

def CsrRmwOp.toFunct3 (op : CsrRmwOp) (useImm : Bool) : BitVec 3 :=
  match op, useImm with
  | .rw, false => FUNCT3_CSRRW
  | .rs, false => FUNCT3_CSRRS
  | .rc, false => FUNCT3_CSRRC
  | .rw, true  => FUNCT3_CSRRWI
  | .rs, true  => FUNCT3_CSRRSI
  | .rc, true  => FUNCT3_CSRRCI

/-- Machine-mode trap/return system instructions (`ECALL`, `EBREAK`, `MRET`). -/
inductive SysPrivOp where
  | ecall | ebreak | mret
  deriving Repr, BEq, DecidableEq

def SysPrivOp.toCsrField : SysPrivOp → BitVec 12
  | .ecall  => 0x000#12
  | .ebreak => 0x001#12
  | .mret   => 0x302#12

/-! ### Canonical Format Encoders & Complete Algebraic `Instr` AST -/

def encR (funct7 : BitVec 7) (rs2 rs1 : BitVec 5) (funct3 : BitVec 3) (rd : BitVec 5) : BitVec 32 :=
  funct7 ++ rs2 ++ rs1 ++ funct3 ++ rd ++ OPCODE_R_TYPE

def encI (imm12 : BitVec 12) (rs1 : BitVec 5) (funct3 : BitVec 3) (rd : BitVec 5) (op : BitVec 7) : BitVec 32 :=
  imm12 ++ rs1 ++ funct3 ++ rd ++ op

def encS (imm12 : BitVec 12) (rs2 rs1 : BitVec 5) (funct3 : BitVec 3) : BitVec 32 :=
  (imm12.extractLsb' 5 7) ++ rs2 ++ rs1 ++ funct3 ++ (imm12.extractLsb' 0 5) ++ OPCODE_STORE

def encB (imm13 : BitVec 13) (rs2 rs1 : BitVec 5) (funct3 : BitVec 3) : BitVec 32 :=
  (imm13.extractLsb' 12 1) ++ (imm13.extractLsb' 5 6) ++ rs2 ++ rs1 ++ funct3 ++
  (imm13.extractLsb' 1 4) ++ (imm13.extractLsb' 11 1) ++ OPCODE_BRANCH

def encU (imm20 : BitVec 20) (rd : BitVec 5) (op : BitVec 7) : BitVec 32 :=
  imm20 ++ rd ++ op

def encJ (imm21 : BitVec 21) (rd : BitVec 5) : BitVec 32 :=
  (imm21.extractLsb' 20 1) ++ (imm21.extractLsb' 1 10) ++ (imm21.extractLsb' 11 1) ++
  (imm21.extractLsb' 12 8) ++ rd ++ OPCODE_JAL

def encCsr (csr : BitVec 12) (rs1OrUimm : BitVec 5) (funct3 : BitVec 3) (rd : BitVec 5) : BitVec 32 :=
  csr ++ rs1OrUimm ++ funct3 ++ rd ++ OPCODE_SYSTEM

def encFence (fm : BitVec 4 := 0#4) (pred succ : BitVec 4 := 0xF#4) : BitVec 32 :=
  (fm ++ pred ++ succ) ++ 0#5 ++ 0b000#3 ++ 0#5 ++ OPCODE_FENCE

/-- Complete algebraic AST of all 46 RV32I + Zicsr + Machine-Mode instructions. -/
inductive Instr where
  | regAlu (op : RegAluOp) (rd rs1 rs2 : BitVec 5)
  | immAlu (op : ImmAluOp) (rd rs1 : BitVec 5)
  | lui    (rd : BitVec 5) (imm20 : BitVec 20)
  | auipc  (rd : BitVec 5) (imm20 : BitVec 20)
  | jal    (rd : BitVec 5) (imm21 : BitVec 21)
  | jalr   (rd rs1 : BitVec 5) (imm12 : BitVec 12)
  | branch (cond : BranchCond) (rs1 rs2 : BitVec 5) (imm13 : BitVec 13)
  | load   (width : LoadWidth) (rd rs1 : BitVec 5) (imm12 : BitVec 12)
  | store  (width : StoreWidth) (rs1 rs2 : BitVec 5) (imm12 : BitVec 12)
  | fence  (fm pred succ : BitVec 4)
  | csrReg (op : CsrRmwOp) (rd rs1 : BitVec 5) (csr : BitVec 12)
  | csrImm (op : CsrRmwOp) (rd : BitVec 5) (uimm : BitVec 5) (csr : BitVec 12)
  | system (op : SysPrivOp)
  deriving Repr, BEq, DecidableEq

/-- Encode an algebraic RV32I `Instr` into its 32-bit machine instruction word. -/
def Instr.encode : Instr → BitVec 32
  | .regAlu op rd rs1 rs2     => encR op.toFunct7 rs2 rs1 op.toFunct3 rd
  | .immAlu op rd rs1         => encI op.toImm12 rs1 op.toFunct3 rd OPCODE_I_TYPE
  | .lui rd imm20             => encU imm20 rd OPCODE_LUI
  | .auipc rd imm20           => encU imm20 rd OPCODE_AUIPC
  | .jal rd imm21             => encJ imm21 rd
  | .jalr rd rs1 imm12        => encI imm12 rs1 0b000#3 rd OPCODE_JALR
  | .branch cond rs1 rs2 imm  => encB imm rs2 rs1 cond.toFunct3
  | .load width rd rs1 imm12  => encI imm12 rs1 width.toFunct3 rd OPCODE_LOAD
  | .store width rs1 rs2 imm  => encS imm rs2 rs1 width.toFunct3
  | .fence fm pred succ       => encFence fm pred succ
  | .csrReg op rd rs1 csr     => encCsr csr rs1 (op.toFunct3 false) rd
  | .csrImm op rd uimm csr    => encCsr csr uimm (op.toFunct3 true) rd
  | .system op                => encCsr op.toCsrField 0#5 FUNCT3_PRIV 0#5

/-! ### Wire-Level Decoder & Immediate Generator (`rtl/rv32i/rv32i_decode.vhd`) -/

structure DecodedRv32i where
  opcode  : BitVec 7
  rd      : BitVec 5
  funct3  : BitVec 3
  rs1     : BitVec 5
  rs2     : BitVec 5
  funct7  : BitVec 7
  imm     : BitVec 32
  csrAddr : BitVec 12
  uimm    : BitVec 32
  deriving Repr, BEq, DecidableEq

abbrev WireDecoded := DecodedRv32i

/-- Pure specification of the RV32I instruction decoder & immediate generator (`rtl/rv32i/rv32i_decode.vhd`). -/
def rv32iDecode (inst : BitVec 32) : DecodedRv32i :=
  let op      := inst.extractLsb' 0 7
  let rd      := inst.extractLsb' 7 5
  let funct3  := inst.extractLsb' 12 3
  let rs1     := inst.extractLsb' 15 5
  let rs2     := inst.extractLsb' 20 5
  let funct7  := inst.extractLsb' 25 7
  let csrAddr := inst.extractLsb' 20 12
  let uimm    := rs1.zeroExtend 32
  let imm : BitVec 32 :=
    if op == OPCODE_I_TYPE || op == OPCODE_LOAD || op == OPCODE_JALR then
      (inst.extractLsb' 20 12).signExtend 32
    else if op == OPCODE_STORE then
      ((inst.extractLsb' 25 7) ++ (inst.extractLsb' 7 5)).signExtend 32
    else if op == OPCODE_BRANCH then
      let b12 := inst.extractLsb' 31 1
      let b11 := inst.extractLsb' 7 1
      let b10_5 := inst.extractLsb' 25 6
      let b4_1 := inst.extractLsb' 8 4
      (b12 ++ b11 ++ b10_5 ++ b4_1 ++ 0#1).signExtend 32
    else if op == OPCODE_LUI || op == OPCODE_AUIPC then
      (inst.extractLsb' 12 20) ++ 0#12
    else if op == OPCODE_JAL then
      let j20 := inst.extractLsb' 31 1
      let j19_12 := inst.extractLsb' 12 8
      let j11 := inst.extractLsb' 20 1
      let j10_1 := inst.extractLsb' 21 10
      (j20 ++ j19_12 ++ j11 ++ j10_1 ++ 0#1).signExtend 32
    else if op == OPCODE_SYSTEM then
      rs1.zeroExtend 32
    else
      0#32
  { opcode := op, rd := rd, funct3 := funct3, rs1 := rs1, rs2 := rs2,
    funct7 := funct7, imm := imm, csrAddr := csrAddr, uimm := uimm }

abbrev decodeWire := rv32iDecode

/-! ### Immediate Invariants & Encoder-Decoder Roundtrip Theorems (Proven via `bv_decide`) -/

/-- Branch (B-type) immediate is always 2-byte aligned (LSB = 0) and sign-extends bit 31. -/
theorem decode_branch_imm_aligned (inst : BitVec 32)
    (h : inst.extractLsb' 0 7 = OPCODE_BRANCH) :
    (rv32iDecode inst).imm.getLsbD 0 = false ∧ (rv32iDecode inst).imm.msb = inst.msb := by
  simp only [rv32iDecode, h, OPCODE_BRANCH, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_JALR, OPCODE_STORE]
  bv_decide

/-- Jump (J-type) immediate is always 2-byte aligned (LSB = 0) and sign-extends bit 31. -/
theorem decode_jal_imm_aligned (inst : BitVec 32)
    (h : inst.extractLsb' 0 7 = OPCODE_JAL) :
    (rv32iDecode inst).imm.getLsbD 0 = false ∧ (rv32iDecode inst).imm.msb = inst.msb := by
  simp only [rv32iDecode, h, OPCODE_JAL, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_JALR,
             OPCODE_STORE, OPCODE_BRANCH, OPCODE_LUI, OPCODE_AUIPC]
  bv_decide

/-- Upper (U-type: LUI/AUIPC) immediate always has lower 12 bits cleared. -/
theorem decode_utype_imm_low12_zero (inst : BitVec 32)
    (h : inst.extractLsb' 0 7 = OPCODE_LUI ∨ inst.extractLsb' 0 7 = OPCODE_AUIPC) :
    (rv32iDecode inst).imm.truncate 12 = 0#12 := by
  rcases h with h | h <;>
  · simp only [rv32iDecode, h, OPCODE_LUI, OPCODE_AUIPC, OPCODE_I_TYPE, OPCODE_LOAD,
               OPCODE_JALR, OPCODE_STORE, OPCODE_BRANCH]
    bv_decide

/-- I-type immediate sign-extends bit 31 across bits [31:11]. -/
theorem decode_itype_sign_ext (inst : BitVec 32)
    (h : inst.extractLsb' 0 7 = OPCODE_I_TYPE) :
    (rv32iDecode inst).imm.msb = inst.msb := by
  simp only [rv32iDecode, h, OPCODE_I_TYPE]
  bv_decide

/-- S-type immediate sign-extends bit 31 across bits [31:11]. -/
theorem decode_stype_sign_ext (inst : BitVec 32)
    (h : inst.extractLsb' 0 7 = OPCODE_STORE) :
    (rv32iDecode inst).imm.msb = inst.msb := by
  simp only [rv32iDecode, h, OPCODE_STORE, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_JALR]
  bv_decide

/-- SYSTEM uimm is always in range [0, 31] (upper 27 bits are 0). -/
theorem decode_uimm_upper_zero (inst : BitVec 32) :
    ((rv32iDecode inst).uimm >>> 5) = 0#32 := by
  simp only [rv32iDecode]
  bv_decide

/-- Roundtrip: decoding `encR` recovers all R-type fields. -/
theorem decode_encR (f7 : BitVec 7) (rs2 rs1 : BitVec 5) (f3 : BitVec 3) (rd : BitVec 5) :
    let d := rv32iDecode (encR f7 rs2 rs1 f3 rd)
    d.opcode = OPCODE_R_TYPE ∧ d.rd = rd ∧ d.funct3 = f3 ∧
    d.rs1 = rs1 ∧ d.rs2 = rs2 ∧ d.funct7 = f7 ∧ d.imm = 0#32 := by
  simp only [rv32iDecode, encR, OPCODE_R_TYPE, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_JALR,
             OPCODE_STORE, OPCODE_BRANCH, OPCODE_LUI, OPCODE_AUIPC, OPCODE_JAL, OPCODE_SYSTEM]
  bv_decide

/-- Roundtrip: decoding `encI` on `OPCODE_I_TYPE`, `OPCODE_LOAD`, or `OPCODE_JALR` recovers all fields
    and sign-extends `imm12` to 32 bits. -/
theorem decode_encI (imm12 : BitVec 12) (rs1 : BitVec 5) (f3 : BitVec 3) (rd : BitVec 5)
    (op : BitVec 7) (hop : op = OPCODE_I_TYPE ∨ op = OPCODE_LOAD ∨ op = OPCODE_JALR) :
    let d := rv32iDecode (encI imm12 rs1 f3 rd op)
    d.opcode = op ∧ d.rd = rd ∧ d.funct3 = f3 ∧ d.rs1 = rs1 ∧
    d.imm = imm12.signExtend 32 ∧ d.csrAddr = imm12 ∧ d.funct7 = imm12.extractLsb' 5 7 := by
  rcases hop with rfl | rfl | rfl <;>
  · simp only [rv32iDecode, encI, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_JALR]
    bv_decide

/-- Roundtrip: decoding `encS` recovers `rs1`, `rs2`, `funct3`, and sign-extended `imm12`. -/
theorem decode_encS (imm12 : BitVec 12) (rs2 rs1 : BitVec 5) (f3 : BitVec 3) :
    let d := rv32iDecode (encS imm12 rs2 rs1 f3)
    d.opcode = OPCODE_STORE ∧ d.funct3 = f3 ∧ d.rs1 = rs1 ∧ d.rs2 = rs2 ∧
    d.imm = imm12.signExtend 32 := by
  simp only [rv32iDecode, encS, OPCODE_STORE, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_JALR]
  bv_decide

/-- Roundtrip: decoding `encB` with 2-byte aligned `imm13` (`imm13[0] = 0`) recovers `rs1`, `rs2`,
    `funct3`, and sign-extended `imm13`. -/
theorem decode_encB (imm13 : BitVec 13) (rs2 rs1 : BitVec 5) (f3 : BitVec 3)
    (halign : imm13.getLsbD 0 = false) :
    let d := rv32iDecode (encB imm13 rs2 rs1 f3)
    d.opcode = OPCODE_BRANCH ∧ d.funct3 = f3 ∧ d.rs1 = rs1 ∧ d.rs2 = rs2 ∧
    d.imm = imm13.signExtend 32 := by
  simp only [rv32iDecode, encB, OPCODE_BRANCH, OPCODE_STORE, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_JALR]
  bv_decide

/-- Roundtrip: decoding `encU` on `OPCODE_LUI` or `OPCODE_AUIPC` recovers `rd` and `imm20 ++ 0#12`. -/
theorem decode_encU (imm20 : BitVec 20) (rd : BitVec 5) (op : BitVec 7)
    (hop : op = OPCODE_LUI ∨ op = OPCODE_AUIPC) :
    let d := rv32iDecode (encU imm20 rd op)
    d.opcode = op ∧ d.rd = rd ∧ d.imm = imm20 ++ 0#12 := by
  rcases hop with rfl | rfl <;>
  · simp only [rv32iDecode, encU, OPCODE_LUI, OPCODE_AUIPC, OPCODE_BRANCH,
               OPCODE_STORE, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_JALR]
    bv_decide

/-- Roundtrip: decoding `encJ` with 2-byte aligned `imm21` (`imm21[0] = 0`) recovers `rd` and
    sign-extended `imm21`. -/
theorem decode_encJ (imm21 : BitVec 21) (rd : BitVec 5)
    (halign : imm21.getLsbD 0 = false) :
    let d := rv32iDecode (encJ imm21 rd)
    d.opcode = OPCODE_JAL ∧ d.rd = rd ∧ d.imm = imm21.signExtend 32 := by
  simp only [rv32iDecode, encJ, OPCODE_JAL, OPCODE_LUI, OPCODE_AUIPC, OPCODE_BRANCH,
             OPCODE_STORE, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_JALR]
  bv_decide

/-- Roundtrip: decoding `encCsr` recovers `csrAddr`, `rs1`, `funct3`, `rd`, and zero-extended `uimm`. -/
theorem decode_encCsr (csr : BitVec 12) (rs1OrUimm : BitVec 5) (f3 : BitVec 3) (rd : BitVec 5) :
    let d := rv32iDecode (encCsr csr rs1OrUimm f3 rd)
    d.opcode = OPCODE_SYSTEM ∧ d.csrAddr = csr ∧ d.rs1 = rs1OrUimm ∧
    d.funct3 = f3 ∧ d.rd = rd ∧ d.uimm = rs1OrUimm.zeroExtend 32 := by
  simp only [rv32iDecode, encCsr, OPCODE_SYSTEM, OPCODE_JAL, OPCODE_LUI, OPCODE_AUIPC,
             OPCODE_BRANCH, OPCODE_STORE, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_JALR]
  bv_decide

end HackCpuFormal.Rv32i
