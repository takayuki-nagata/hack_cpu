import Std.Tactic.BVDecide
import HackCpuFormal.Rv32i.Types

namespace HackCpuFormal.Rv32i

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

/-! ### Decoder & Immediate Generator Theorems (Proven via `bv_decide`) -/

/-- Branch (B-type) immediate is always 2-byte aligned (LSB = 0). -/
theorem decode_branch_imm_aligned (inst : BitVec 32)
    (h : inst.extractLsb' 0 7 = OPCODE_BRANCH) :
    (rv32iDecode inst).imm.getLsbD 0 = false := by
  simp only [rv32iDecode, h, OPCODE_BRANCH, OPCODE_I_TYPE, OPCODE_LOAD, OPCODE_JALR, OPCODE_STORE]
  bv_decide

/-- Jump (J-type) immediate is always 2-byte aligned (LSB = 0). -/
theorem decode_jal_imm_aligned (inst : BitVec 32)
    (h : inst.extractLsb' 0 7 = OPCODE_JAL) :
    (rv32iDecode inst).imm.getLsbD 0 = false := by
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

/-- SYSTEM uimm is always in range [0, 31] (upper 27 bits are 0). -/
theorem decode_uimm_upper_zero (inst : BitVec 32) :
    ((rv32iDecode inst).uimm >>> 5) = 0#32 := by
  simp only [rv32iDecode]
  bv_decide

end HackCpuFormal.Rv32i
