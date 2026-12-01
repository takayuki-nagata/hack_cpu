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

/-! ### Algebraic RV32I + Zicsr + Machine-Mode Instruction AST (All 47 Instructions) -/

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

/-- Complete algebraic AST of all 47 RV32I + Zicsr + Machine-Mode instructions.
    Note: `jal` takes 20-bit halfword offset `imm20` (`offset[20:1]`) and `branch` takes
    12-bit halfword offset `imm12` (`offset[12:1]`) so that `Instr.encode` is strictly injective. -/
inductive Instr where
  | regAlu (op : RegAluOp) (rd rs1 rs2 : BitVec 5)
  | immAlu (op : ImmAluOp) (rd rs1 : BitVec 5)
  | lui    (rd : BitVec 5) (imm20 : BitVec 20)
  | auipc  (rd : BitVec 5) (imm20 : BitVec 20)
  | jal    (rd : BitVec 5) (imm20 : BitVec 20)
  | jalr   (rd rs1 : BitVec 5) (imm12 : BitVec 12)
  | branch (cond : BranchCond) (rs1 rs2 : BitVec 5) (imm12 : BitVec 12)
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
  | .jal rd imm20             => encJ (imm20 ++ 0#1) rd
  | .jalr rd rs1 imm12        => encI imm12 rs1 0b000#3 rd OPCODE_JALR
  | .branch cond rs1 rs2 imm  => encB (imm ++ 0#1) rs2 rs1 cond.toFunct3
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

/-- `FENCE` field-level roundtrip theorem (`opcode = OPCODE_FENCE`, `csrAddr = fm ++ pred ++ succ`). -/
theorem decode_encFence (fm pred succ : BitVec 4) :
    let d := rv32iDecode (encFence fm pred succ)
    d.opcode = OPCODE_FENCE ∧ d.rd = 0#5 ∧ d.funct3 = 0b000#3 ∧
    d.rs1 = 0#5 ∧ d.csrAddr = fm ++ pred ++ succ ∧ d.imm = 0#32 := by
  simp only [rv32iDecode, encFence, OPCODE_FENCE, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_JALR,
             OPCODE_STORE, OPCODE_BRANCH, OPCODE_LUI, OPCODE_AUIPC, OPCODE_JAL, OPCODE_SYSTEM]
  bv_decide

/-- Algebraic decoder mapping a 32-bit machine word to its canonical RV32I+Zicsr+M-Trap `Instr` AST,
    or `none` for reserved/unmapped encodings. -/
def Instr.decode? (inst : BitVec 32) : Option Instr :=
  let op     := inst.extractLsb' 0 7
  let rd     := inst.extractLsb' 7 5
  let funct3 := inst.extractLsb' 12 3
  let rs1    := inst.extractLsb' 15 5
  let rs2    := inst.extractLsb' 20 5
  let funct7 := inst.extractLsb' 25 7
  let imm12  := inst.extractLsb' 20 12
  if op == OPCODE_R_TYPE then
    if funct7 == 0b0000000#7 then
      if funct3 == FUNCT3_ADD_SUB then some (.regAlu .add rd rs1 rs2)
      else if funct3 == FUNCT3_SLL then some (.regAlu .sll rd rs1 rs2)
      else if funct3 == FUNCT3_SLT then some (.regAlu .slt rd rs1 rs2)
      else if funct3 == FUNCT3_SLTU then some (.regAlu .sltu rd rs1 rs2)
      else if funct3 == FUNCT3_XOR then some (.regAlu .xor rd rs1 rs2)
      else if funct3 == FUNCT3_SRL_SRA then some (.regAlu .srl rd rs1 rs2)
      else if funct3 == FUNCT3_OR then some (.regAlu .or rd rs1 rs2)
      else some (.regAlu .and rd rs1 rs2)
    else if funct7 == 0b0100000#7 then
      if funct3 == FUNCT3_ADD_SUB then some (.regAlu .sub rd rs1 rs2)
      else if funct3 == FUNCT3_SRL_SRA then some (.regAlu .sra rd rs1 rs2)
      else none
    else none
  else if op == OPCODE_I_TYPE then
    if funct3 == FUNCT3_ADD_SUB then some (.immAlu (.addi imm12) rd rs1)
    else if funct3 == FUNCT3_SLT then some (.immAlu (.slti imm12) rd rs1)
    else if funct3 == FUNCT3_SLTU then some (.immAlu (.sltiu imm12) rd rs1)
    else if funct3 == FUNCT3_XOR then some (.immAlu (.xori imm12) rd rs1)
    else if funct3 == FUNCT3_OR then some (.immAlu (.ori imm12) rd rs1)
    else if funct3 == FUNCT3_AND then some (.immAlu (.andi imm12) rd rs1)
    else if funct3 == FUNCT3_SLL then
      if funct7 == 0b0000000#7 then some (.immAlu (.slli rs2) rd rs1) else none
    else
      if funct7 == 0b0000000#7 then some (.immAlu (.srli rs2) rd rs1)
      else if funct7 == 0b0100000#7 then some (.immAlu (.srai rs2) rd rs1)
      else none
  else if op == OPCODE_LUI then
    some (.lui rd (inst.extractLsb' 12 20))
  else if op == OPCODE_AUIPC then
    some (.auipc rd (inst.extractLsb' 12 20))
  else if op == OPCODE_JAL then
    let j20 := inst.extractLsb' 31 1
    let j19_12 := inst.extractLsb' 12 8
    let j11 := inst.extractLsb' 20 1
    let j10_1 := inst.extractLsb' 21 10
    some (.jal rd (j20 ++ j19_12 ++ j11 ++ j10_1))
  else if op == OPCODE_JALR then
    if funct3 == 0b000#3 then some (.jalr rd rs1 imm12) else none
  else if op == OPCODE_BRANCH then
    let b12 := inst.extractLsb' 31 1
    let b11 := inst.extractLsb' 7 1
    let b10_5 := inst.extractLsb' 25 6
    let b4_1 := inst.extractLsb' 8 4
    let bImm12 := b12 ++ b11 ++ b10_5 ++ b4_1
    if funct3 == FUNCT3_BEQ then some (.branch .beq rs1 rs2 bImm12)
    else if funct3 == FUNCT3_BNE then some (.branch .bne rs1 rs2 bImm12)
    else if funct3 == FUNCT3_BLT then some (.branch .blt rs1 rs2 bImm12)
    else if funct3 == FUNCT3_BGE then some (.branch .bge rs1 rs2 bImm12)
    else if funct3 == FUNCT3_BLTU then some (.branch .bltu rs1 rs2 bImm12)
    else if funct3 == FUNCT3_BGEU then some (.branch .bgeu rs1 rs2 bImm12)
    else none
  else if op == OPCODE_LOAD then
    if funct3 == FUNCT3_LB then some (.load .byte rd rs1 imm12)
    else if funct3 == FUNCT3_LH then some (.load .half rd rs1 imm12)
    else if funct3 == FUNCT3_LW then some (.load .word rd rs1 imm12)
    else if funct3 == FUNCT3_LBU then some (.load .byteU rd rs1 imm12)
    else if funct3 == FUNCT3_LHU then some (.load .halfU rd rs1 imm12)
    else none
  else if op == OPCODE_STORE then
    let sImm12 := funct7 ++ rd
    if funct3 == FUNCT3_SB then some (.store .byte rs1 rs2 sImm12)
    else if funct3 == FUNCT3_SH then some (.store .half rs1 rs2 sImm12)
    else if funct3 == FUNCT3_SW then some (.store .word rs1 rs2 sImm12)
    else none
  else if op == OPCODE_FENCE then
    if rd == 0#5 && funct3 == 0b000#3 && rs1 == 0#5 then
      some (.fence (inst.extractLsb' 28 4) (inst.extractLsb' 24 4) (inst.extractLsb' 20 4))
    else none
  else if op == OPCODE_SYSTEM then
    if funct3 == FUNCT3_CSRRW then some (.csrReg .rw rd rs1 imm12)
    else if funct3 == FUNCT3_CSRRS then some (.csrReg .rs rd rs1 imm12)
    else if funct3 == FUNCT3_CSRRC then some (.csrReg .rc rd rs1 imm12)
    else if funct3 == FUNCT3_CSRRWI then some (.csrImm .rw rd rs1 imm12)
    else if funct3 == FUNCT3_CSRRSI then some (.csrImm .rs rd rs1 imm12)
    else if funct3 == FUNCT3_CSRRCI then some (.csrImm .rc rd rs1 imm12)
    else if funct3 == FUNCT3_PRIV && rd == 0#5 && rs1 == 0#5 then
      if imm12 == 0x000#12 then some (.system .ecall)
      else if imm12 == 0x001#12 then some (.system .ebreak)
      else if imm12 == 0x302#12 then some (.system .mret)
      else none
    else none
  else none

private theorem extract_encR (f7 : BitVec 7) (rs2 rs1 : BitVec 5) (f3 : BitVec 3) (rd : BitVec 5) :
    (encR f7 rs2 rs1 f3 rd).extractLsb' 0 7 = OPCODE_R_TYPE ∧
    (encR f7 rs2 rs1 f3 rd).extractLsb' 7 5 = rd ∧
    (encR f7 rs2 rs1 f3 rd).extractLsb' 12 3 = f3 ∧
    (encR f7 rs2 rs1 f3 rd).extractLsb' 15 5 = rs1 ∧
    (encR f7 rs2 rs1 f3 rd).extractLsb' 20 5 = rs2 ∧
    (encR f7 rs2 rs1 f3 rd).extractLsb' 25 7 = f7 := by
  simp only [encR, OPCODE_R_TYPE]; bv_decide

private theorem extract_encI (imm12 : BitVec 12) (rs1 : BitVec 5) (f3 : BitVec 3) (rd : BitVec 5) (op : BitVec 7) :
    (encI imm12 rs1 f3 rd op).extractLsb' 0 7 = op ∧
    (encI imm12 rs1 f3 rd op).extractLsb' 7 5 = rd ∧
    (encI imm12 rs1 f3 rd op).extractLsb' 12 3 = f3 ∧
    (encI imm12 rs1 f3 rd op).extractLsb' 15 5 = rs1 ∧
    (encI imm12 rs1 f3 rd op).extractLsb' 20 12 = imm12 ∧
    (encI imm12 rs1 f3 rd op).extractLsb' 20 5 = imm12.extractLsb' 0 5 ∧
    (encI imm12 rs1 f3 rd op).extractLsb' 25 7 = imm12.extractLsb' 5 7 := by
  simp only [encI]; bv_decide

private theorem extract_encU (imm20 : BitVec 20) (rd : BitVec 5) (op : BitVec 7) :
    (encU imm20 rd op).extractLsb' 0 7 = op ∧
    (encU imm20 rd op).extractLsb' 7 5 = rd ∧
    (encU imm20 rd op).extractLsb' 12 20 = imm20 := by
  simp only [encU]; bv_decide

private theorem extract_encJ (imm20 : BitVec 20) (rd : BitVec 5) :
    (encJ (imm20 ++ 0#1) rd).extractLsb' 0 7 = OPCODE_JAL ∧
    (encJ (imm20 ++ 0#1) rd).extractLsb' 7 5 = rd ∧
    ((encJ (imm20 ++ 0#1) rd).extractLsb' 31 1 ++
     (encJ (imm20 ++ 0#1) rd).extractLsb' 12 8 ++
     (encJ (imm20 ++ 0#1) rd).extractLsb' 20 1 ++
     (encJ (imm20 ++ 0#1) rd).extractLsb' 21 10) = imm20 := by
  simp only [encJ, OPCODE_JAL]; bv_decide

private theorem extract_encB (imm12 : BitVec 12) (rs2 rs1 : BitVec 5) (f3 : BitVec 3) :
    (encB (imm12 ++ 0#1) rs2 rs1 f3).extractLsb' 0 7 = OPCODE_BRANCH ∧
    (encB (imm12 ++ 0#1) rs2 rs1 f3).extractLsb' 12 3 = f3 ∧
    (encB (imm12 ++ 0#1) rs2 rs1 f3).extractLsb' 15 5 = rs1 ∧
    (encB (imm12 ++ 0#1) rs2 rs1 f3).extractLsb' 20 5 = rs2 ∧
    ((encB (imm12 ++ 0#1) rs2 rs1 f3).extractLsb' 31 1 ++
     (encB (imm12 ++ 0#1) rs2 rs1 f3).extractLsb' 7 1 ++
     (encB (imm12 ++ 0#1) rs2 rs1 f3).extractLsb' 25 6 ++
     (encB (imm12 ++ 0#1) rs2 rs1 f3).extractLsb' 8 4) = imm12 := by
  simp only [encB, OPCODE_BRANCH]; bv_decide

private theorem extract_encS (imm12 : BitVec 12) (rs2 rs1 : BitVec 5) (f3 : BitVec 3) :
    (encS imm12 rs2 rs1 f3).extractLsb' 0 7 = OPCODE_STORE ∧
    (encS imm12 rs2 rs1 f3).extractLsb' 12 3 = f3 ∧
    (encS imm12 rs2 rs1 f3).extractLsb' 15 5 = rs1 ∧
    (encS imm12 rs2 rs1 f3).extractLsb' 20 5 = rs2 ∧
    ((encS imm12 rs2 rs1 f3).extractLsb' 25 7 ++ (encS imm12 rs2 rs1 f3).extractLsb' 7 5) = imm12 := by
  simp only [encS, OPCODE_STORE]; bv_decide

private theorem extract_encFence (fm pred succ : BitVec 4) :
    (encFence fm pred succ).extractLsb' 0 7 = OPCODE_FENCE ∧
    (encFence fm pred succ).extractLsb' 7 5 = 0#5 ∧
    (encFence fm pred succ).extractLsb' 12 3 = 0b000#3 ∧
    (encFence fm pred succ).extractLsb' 15 5 = 0#5 ∧
    (encFence fm pred succ).extractLsb' 28 4 = fm ∧
    (encFence fm pred succ).extractLsb' 24 4 = pred ∧
    (encFence fm pred succ).extractLsb' 20 4 = succ := by
  simp only [encFence, OPCODE_FENCE]; bv_decide

private theorem extract_encCsr (csr : BitVec 12) (rs1 : BitVec 5) (f3 : BitVec 3) (rd : BitVec 5) :
    (encCsr csr rs1 f3 rd).extractLsb' 0 7 = OPCODE_SYSTEM ∧
    (encCsr csr rs1 f3 rd).extractLsb' 7 5 = rd ∧
    (encCsr csr rs1 f3 rd).extractLsb' 12 3 = f3 ∧
    (encCsr csr rs1 f3 rd).extractLsb' 15 5 = rs1 ∧
    (encCsr csr rs1 f3 rd).extractLsb' 20 12 = csr := by
  simp only [encCsr, OPCODE_SYSTEM]; bv_decide

private theorem extract_shift_imm (f7 : BitVec 7) (sh : BitVec 5) :
    (f7 ++ sh).extractLsb' 0 5 = sh ∧ (f7 ++ sh).extractLsb' 5 7 = f7 := by
  bv_decide

/-- **Complete RV32I + Zicsr + M-Trap AST Roundtrip Theorem**:
    Decoding any encoded `Instr` recovers the exact algebraic AST across all 47 instructions. -/
theorem Instr.decode?_encode (i : Instr) : Instr.decode? i.encode = some i := by
  cases i with
  | regAlu op rd rs1 rs2 =>
    have ⟨h0, h1, h2, h3, h4, h5⟩ := extract_encR op.toFunct7 rs2 rs1 op.toFunct3 rd
    simp only [Instr.encode, Instr.decode?, h0, h1, h2, h3, h4, h5]
    cases op <;> rfl
  | immAlu op rd rs1 =>
    have ⟨h0, h1, h2, h3, h4, h5, h6⟩ := extract_encI op.toImm12 rs1 op.toFunct3 rd OPCODE_I_TYPE
    simp only [Instr.encode, Instr.decode?, h0, h1, h2, h3, h4, h5, h6]
    cases op with
    | addi _ | slti _ | sltiu _ | xori _ | ori _ | andi _ => rfl
    | slli sh =>
      have ⟨hs1, hs2⟩ := extract_shift_imm 0b0000000#7 sh
      simp only [ImmAluOp.toFunct3, ImmAluOp.toImm12, hs1, hs2]; rfl
    | srli sh =>
      have ⟨hs1, hs2⟩ := extract_shift_imm 0b0000000#7 sh
      simp only [ImmAluOp.toFunct3, ImmAluOp.toImm12, hs1, hs2]; rfl
    | srai sh =>
      have ⟨hs1, hs2⟩ := extract_shift_imm 0b0100000#7 sh
      simp only [ImmAluOp.toFunct3, ImmAluOp.toImm12, hs1, hs2]; rfl
  | lui rd imm20 =>
    have ⟨h0, h1, h2⟩ := extract_encU imm20 rd OPCODE_LUI
    simp only [Instr.encode, Instr.decode?, h0, h1, h2]; rfl
  | auipc rd imm20 =>
    have ⟨h0, h1, h2⟩ := extract_encU imm20 rd OPCODE_AUIPC
    simp only [Instr.encode, Instr.decode?, h0, h1, h2]; rfl
  | jal rd imm20 =>
    have ⟨h0, h1, h2⟩ := extract_encJ imm20 rd
    simp only [Instr.encode, Instr.decode?, h0, h1, h2]; rfl
  | jalr rd rs1 imm12 =>
    have ⟨h0, h1, h2, h3, h4, _, _⟩ := extract_encI imm12 rs1 0b000#3 rd OPCODE_JALR
    simp only [Instr.encode, Instr.decode?, h0, h1, h2, h3, h4]; rfl
  | branch cond rs1 rs2 imm12 =>
    have ⟨h0, h1, h2, h3, h4⟩ := extract_encB imm12 rs2 rs1 cond.toFunct3
    simp only [Instr.encode, Instr.decode?, h0, h1, h2, h3, h4]
    cases cond <;> rfl
  | load width rd rs1 imm12 =>
    have ⟨h0, h1, h2, h3, h4, _, _⟩ := extract_encI imm12 rs1 width.toFunct3 rd OPCODE_LOAD
    simp only [Instr.encode, Instr.decode?, h0, h1, h2, h3, h4]
    cases width <;> rfl
  | store width rs1 rs2 imm12 =>
    have ⟨h0, h1, h2, h3, h4⟩ := extract_encS imm12 rs2 rs1 width.toFunct3
    simp only [Instr.encode, Instr.decode?, h0, h1, h2, h3, h4]
    cases width <;> rfl
  | fence fm pred succ =>
    have ⟨h0, h1, h2, h3, h4, h5, h6⟩ := extract_encFence fm pred succ
    simp only [Instr.encode, Instr.decode?, h0, h1, h2, h3, h4, h5, h6]; rfl
  | csrReg op rd rs1 csr =>
    have ⟨h0, h1, h2, h3, h4⟩ := extract_encCsr csr rs1 (op.toFunct3 false) rd
    simp only [Instr.encode, Instr.decode?, h0, h1, h2, h3, h4]
    cases op <;> rfl
  | csrImm op rd uimm csr =>
    have ⟨h0, h1, h2, h3, h4⟩ := extract_encCsr csr uimm (op.toFunct3 true) rd
    simp only [Instr.encode, Instr.decode?, h0, h1, h2, h3, h4]
    cases op <;> rfl
  | system op =>
    have ⟨h0, h1, h2, h3, h4⟩ := extract_encCsr op.toCsrField 0#5 FUNCT3_PRIV 0#5
    simp only [Instr.encode, Instr.decode?, h0, h1, h2, h3, h4]
    cases op <;> rfl

/-- `Instr.encode` is strictly injective across all 47 RV32I + Zicsr + M-Trap instructions. -/
theorem Instr.encode_injective {i1 i2 : Instr} (h : i1.encode = i2.encode) : i1 = i2 := by
  have h1 := Instr.decode?_encode i1
  have h2 := Instr.decode?_encode i2
  rw [h] at h1
  rw [h1] at h2
  exact Option.some.inj h2

end HackCpuFormal.Rv32i
